# Native dinit services for the core system.
#
# These are hand-written dinit-service(5) definitions in the style of the
# mature dinit distributions (Chimera, KaOS, Artix).  The framework configuration modules (users, /etc, package
# options, mdev.conf, dbus config, ...) are still used for their *data*; only
# the runtime is dinit.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  h = import ./services-lib.nix { inherit config lib pkgs; };
  inherit (h)
    cfg
    mdevd
    udev
    dbus
    getty
    polkit
    seatd
    elogind
    greetd
    accounts
    nm
    rtkit
    plymouth
    vtGuard
    tasks
    localFs
    greetdConfig
    bootStamp
    accountsCommand
    dbusUnit
    polkitDeps
    seatdDeps
    elogindDeps
    dbusCommand
    mdevdCommand
    coldplugCommand
    mdevdDeps
    mdevdWaits
    deviceWait
    deviceTriggerWait
    greetdPrelude
    dbusDeps
    dbusWaits
    gettyDeps
    gettyCommand
    gettyService
    taskOpt
    earlyTargetDeps
    localTargetDeps
    loginTargetDeps
    gettyServices
    ;
in
{
  config = lib.mkIf cfg.enable {
    environment.systemPackages = lib.optional udev.enable udev.package;

    # Chimera/KaOS style rcboot: the trivial early oneshots run as one
    # scripted service instead of one dinit service each.
    dinit.tasks.hostname = {
      command = "${pkgs.nettools}/bin/hostname -F /etc/hostname";
    };

    # These members come from optional framework modules; include only what
    # this configuration actually defines (tests/minimal profiles omit some).
    dinit.taskGroups.rcboot = lib.filter (n: tasks ? ${n}) [
      "modprobe"
      "sysctl"
      "loadkmap"
      "setvesablank"
      "resolvconf"
    ];

    environment.etc."syslog.conf".text = ''
      # kernel + everything at info and above
      *.info;mail.none;authpriv.none;cron.none   /var/log/messages
      authpriv.*                                 /var/log/secure
      cron.*                                     /var/log/cron
      *.emerg                                    *
    '';

    assertions = [
      {
        assertion = !(mdevd.enable && udev.enable);
        message = "dinit: enable either services.mdevd or services.udev, not both";
      }
    ];

    dinit.services = lib.mkMerge [
      {
        # the framework's tmpfiles rules are data, not a service definition; the
        # runner itself is systemd-tmpfiles (the same choice KaOS made).
        tmpfiles = {
          type = "scripted";
          # --remove drops stale entries; /run/nologin left over from a previous
          # boot would block logins (same command KaOS uses).
          # dinit executes `command` directly (no shell), so the cleanup step
          # has to live in a script instead of after a `;`.
          command = pkgs.writeShellScript "dinit-tmpfiles" ''
            ${pkgs.systemd}/bin/systemd-tmpfiles --create --remove --boot --exclude-prefix=/dev
            ${pkgs.coreutils}/bin/rm -f /run/nologin
          '';
          restart = false;
          "log-type" = "buffer";
        };

        early-target = {
          type = "internal";
          depends-on = earlyTargetDeps;
        };

        local-target = {
          type = "internal";
          depends-on = localTargetDeps;
        };

        login-target = {
          type = "internal";
          depends-on = loginTargetDeps;
        };

        # Chimera-style ordering sentinels for the network and time stages.
        # Consumers depend on these targets instead of on individual daemons.
        "network.target" = {
          type = "internal";
          depends-on = [ "local-target" ];
        };

        "time-sync.target" = {
          type = "internal";
          depends-on = [ "local-target" ] ++ lib.optional (config.dinit.services ? chronyd) "chronyd";
        };

        # Early-boot stages, mirroring dinit-chimera's early-* targets.
        "early-prepare.target" = {
          type = "internal";
          depends-on = [ "tmpfiles" ];
        };

        "early-modules.target" = {
          type = "internal";
          depends-on = [ "early-prepare.target" ] ++ lib.optional (config.dinit.services ? rcboot) "rcboot";
        };

        "early-fs-pre.target" = {
          type = "internal";
          depends-on = [ "early-modules.target" ];
        };

        "early-fs-local.target" = {
          type = "internal";
          depends-on = [
            "early-fs-pre.target"
            "local-fs"
          ];
        };

        "early-devices.target" = {
          type = "internal";
          depends-on = [ "early-fs-local.target" ] ++ deviceWait;
        };

        "early-console.target" = {
          type = "internal";
          depends-on = [ "early-devices.target" ];
        };

        # Manual rescue entries: `dinitctl start recovery` / `single`
        # (root shell via sulogin).  Kept out of boot.d on purpose.
        recovery = {
          type = "process";
          command = "${pkgs.util-linux}/bin/sulogin";
          restart = false;
          options = "starts-on-console";
          enable = false;
        };

        single = {
          type = "process";
          command = "${pkgs.util-linux}/bin/sulogin";
          restart = false;
          options = "shares-console";
          enable = false;
        };

        # sysklogd 2.8 reads /proc/kmsg itself (-k keeps the kernel facility),
        # so no separate klogd is needed.  -F keeps it in the foreground for
        # dinit to supervise.  Everything syslog(3)-using programs write lands
        # in /var/log/messages (and authpriv/cron in their own files).
        syslogd = {
          type = "process";
          command = "${pkgs.sysklogd}/bin/syslogd -F -T -k";
          depends-on = [ "tmpfiles" ];
          # syslogd caches the host name at startup; it must not come up
          # before the hostname service has written /etc/hostname, otherwise
          # every line is tagged "(none)".
          waits-for = [ "hostname" ];
          restart = true;
          "restart-delay" = 1;
          "log-type" = "buffer";
        };

        # mount everything in /etc/fstab that stage 1 did not mount; this has
        # to run after the device manager so by-uuid/by-label paths exist.
        local-fs = {
          type = "scripted";
          command = "${localFs}";
          # mount -a only needs the device nodes (and the script waits for
          # them itself); the full coldplug settle is not on the boot path
          depends-on = deviceTriggerWait;
          restart = false;
          "log-type" = "buffer";
        };
      }

    ];
  };
}
