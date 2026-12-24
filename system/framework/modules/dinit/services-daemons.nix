# 核心守护进程服务（从 services.nix 拆出）。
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
    dinit.services = lib.mkMerge [
      (lib.mkIf dbus.enable {
        dbusd = {
          type = "process";
          command = "${dbusCommand}";
          depends-on = dbusDeps;
          "ready-notification" = "pipefd:4";
          "smooth-recovery" = true;
          "log-type" = "buffer";
          # a failed wrapper must not keep the session bus down; the bus
          # itself needs no devices, so only wait for the coldplug trigger
          waits-for = dbusWaits ++ deviceTriggerWait;
        };
      })

      (lib.mkIf polkit.enable {
        polkitd = {
          type = "process";
          # D-Bus activation (org.freedesktop.PolicyKit1.service) execs polkitd
          # directly when the name is not yet owned, which races this service
          # during boot and makes one of them exit 1.  --replace lets dinit's
          # instance take the bus name from any activated duplicate; the
          # polkit module service does the same.
          command = "${lib.getLib polkit.package}/lib/polkit-1/polkitd ${lib.escapeShellArgs polkit.extraArgs} --replace";
          depends-on = dbusUnit;
          "smooth-recovery" = true;
          "log-type" = "buffer";
        };
      })
      (lib.mkIf seatd.enable {
        seatd = {
          type = "process";
          command = "${pkgs.seatd.bin}/bin/seatd -n 4 -u root -g ${seatd.group}${lib.optionalString seatd.debug " -l debug"}";
          "ready-notification" = "pipefd:4";
          restart = true;
          "restart-delay" = 1;
          "log-type" = "buffer";
        };
      })

      (lib.mkIf accounts.enable {
        accounts-daemon = {
          type = "process";
          command = "${accountsCommand}";
          depends-on = dbusUnit;
          waits-for = polkitDeps;
          "smooth-recovery" = true;
          "log-type" = "buffer";
        };
      })

      (lib.mkIf nm.enable {
        NetworkManager = {
          type = "process";
          command = "${nm.package}/bin/NetworkManager --no-daemon";
          depends-on = dbusUnit ++ [ "network.target" ];
          # Wi-Fi 后端（wpa_supplicant）起来之前 NM 会把无线标成 unavailable；
          # 等它一下，避免开机后要等 NM 重新探测 D-Bus 名称。
          waits-for =
            polkitDeps
            ++ lib.optional
              (config.networking.networkmanager.wifi.backend == "wpa_supplicant" && config.dinit.services ? wpa_supplicant)
              "wpa_supplicant"
            ++ lib.optional
              (config.networking.networkmanager.wifi.backend == "iwd" && config.dinit.services ? iwd)
              "iwd";
          restart = true;
          "restart-delay" = 1;
          "log-type" = "buffer";
        };
      })

      (lib.mkIf rtkit.enable {
        rtkit-daemon = {
          type = "process";
          command = "${rtkit.package}/libexec/rtkit-daemon ${lib.escapeShellArgs rtkit.args}";
          depends-on = dbusUnit;
          waits-for = polkitDeps;
          "smooth-recovery" = true;
          "log-type" = "buffer";
        };
      })

      (lib.mkIf greetd.enable {
        greetd = {
          type = "process";
          command = pkgs.writeShellScript "greetd-start" ''
            mkdir -p /run/boot
            read -r _boot_uptime _ < /proc/uptime 2>/dev/null && echo "$_boot_uptime" > /run/boot/greetd
            exec ${pkgs.greetd}/bin/greetd --config ${greetdConfig}
          '';
          # KaOS: greetd depends on turnstiled and only waits for seatd, so a
          # broken seat does not prevent the text greeter from appearing.
          #
          # plymouth-shutdown is a *hard* dependency on purpose: it starts
          # instantly before greetd, which makes dinit stop it immediately
          # after greetd stops.  Its stop-command then owns the screen from
          # the beginning of the shutdown rollback (a waits-for dependency
          # would let it be started early by boot.d and stopped last, which
          # left console text visible until the very end of the shutdown).
          depends-on =
            dbusUnit
            ++ lib.optional cfg.turnstile.enable "turnstiled"
            ++ lib.optional plymouth.enable "plymouth-shutdown";
          waits-for = [ "login-target" ] ++ lib.optionals plymouth.enable [ "plymouth-quit" ];
          "smooth-recovery" = true;
          restart = true;
          "restart-delay" = 1;
          "log-type" = "buffer";
        };
      })

      # Boot timing: dinit-monitor stamps every service status change so
      # `boottime` can print a blame list (systemd-analyze style).  Cheap and
      # non-critical: if it fails the boot is unaffected.
      {
        boot-timing = {
          type = "process";
          command = pkgs.writeShellScript "dinit-boot-timing" ''
            ${pkgs.coreutils}/bin/mkdir -p /run/boot
            services=
            for f in /etc/dinit.d/*; do
              [ -f "$f" ] || continue
              services="$services ''${f##*/}"
            done
            exec ${cfg.package}/bin/dinit-monitor -s -i -c "${bootStamp} %n %s" $services
          '';
          depends-on = [ "tmpfiles" ];
          restart = false;
          "log-type" = "buffer";
        };
      }

      (lib.mkIf getty.enable gettyServices)
    ];
  };
}
