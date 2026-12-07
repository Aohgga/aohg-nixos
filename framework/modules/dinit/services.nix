# Native dinit services for the core system.
#
# These are hand-written dinit-service(5) definitions, not a translation of
# finit stanzas.  The finix configuration modules (users, /etc, package
# options, mdev.conf, dbus config, ...) are still used for their *data*; only
# the runtime is dinit.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.dinit;

  # these service modules are opt-in; the dinit module must also evaluate in
  # configurations that do not import them (e.g. a greetd-only desktop).
  mdevd = config.services.mdevd;
  udev = config.services.udev;
  dbus = config.services.dbus;
  getty = config.services.getty or { enable = false; };
  polkit = config.services.polkit or { enable = false; };
  seatd = config.services.seatd or { enable = false; };
  elogind = config.services.elogind or { enable = false; };
  greetd = config.services.greetd or { enable = false; };
  accounts = config.services.accounts-daemon or { enable = false; };
  nm = config.services.networkmanager or { enable = false; };
  rtkit = config.services.rtkit or { enable = false; };
  plymouth = config.programs.plymouth or { enable = false; };

  tasks = config.dinit.tasks;

  # Create every mount point before mount -a: with a tmpfs root, /boot and
  # /data do not exist yet, and mount -a does not mkdir for us.
  localFs = pkgs.writeShellScript "dinit-local-fs" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.util-linux
      ]
    }
    ${lib.concatMapStrings (fs: "mkdir -p ${lib.escapeShellArg fs.mountPoint}\n") (
      lib.attrValues config.fileSystems
    )}
    # /dev/disk/by-uuid symlinks are created by udev; wait for exactly the
    # devices this fstab needs instead of for the whole coldplug (udev-settle
    # can take seconds because of GPU/network firmware and is not needed).
    _i=0
    while [ "$_i" -lt 50 ]; do
      _missing=
${lib.concatMapStrings (fs:
  lib.optionalString (lib.hasPrefix "/dev/" fs.device)
    "      [ -e ${lib.escapeShellArg fs.device} ] || _missing=1\n") (lib.attrValues config.fileSystems)}
      [ -z "$_missing" ] && break
      ${pkgs.coreutils}/bin/sleep 0.1
      _i=$((_i + 1))
    done
    out=$(mount -a -v 2>&1)
    rc=$?
    if [ -n "$out" ]; then
      # service log only: a console write would break the splash
      echo "$out"
    fi
    if [ "$rc" -ne 0 ]; then
      echo "local-fs: mount -a exited $rc (some mounts failed)" > /dev/console
    fi
    # A broken /data or /boot must not take the whole session down.
    exit 0
  '';

  greetdConfig = (pkgs.formats.toml { }).generate "greetd.toml" greetd.settings;

  # Timestamp one service status change for `boottime` (systemd-analyze style).
  # Runs once per dinit-monitor event, so keep it to one shell and no extra
  # forks: /run/boot is created by stage 2.
  bootStamp = pkgs.writeShellScript "dinit-boot-stamp" ''
    read -r _boot_uptime _ < /proc/uptime 2>/dev/null || _boot_uptime=0
    echo "$_boot_uptime $1 $2" >> /run/boot/services.log
  '';

  accountsCommand = pkgs.writeShellScript "dinit-accounts-daemon" ''
    export GVFS_DISABLE_FUSE=1
    export GIO_USE_VFS=local
    export GVFS_REMOTE_VOLUME_MONITOR_IGNORE=1
    export XDG_DATA_DIRS=/run/current-system/sw/share
    export NIXOS_USERS_PURE=true
    exec ${accounts.package}/libexec/accounts-daemon${lib.optionalString accounts.debug " --debug"}
  '';

  dbusUnit = lib.optional dbus.enable "dbusd";
  polkitDeps = lib.optional polkit.enable "polkitd";
  seatdDeps = lib.optional seatd.enable "seatd";
  elogindDeps = lib.optional elogind.enable "elogind";

  dbusCommand = pkgs.writeShellScript "dinit-dbusd" ''
    ${dbus.package}/bin/dbus-uuidgen --ensure
    exec ${dbus.package}/bin/dbus-daemon --system --nofork --nopidfile --print-address=4
  '';

  mdevdCommand =
    "${mdevd.package}/bin/mdevd -D 4 -F /run/current-system/firmware -f ${
      config.environment.etc."mdev.conf".source
    }"
    + lib.optionalString (mdevd.nlgroups != null) " -O ${toString mdevd.nlgroups}"
    + lib.optionalString mdevd.debug " -v 3";

  coldplugCommand =
    "${mdevd.package}/bin/mdevd-coldplug"
    + lib.optionalString (mdevd.nlgroups != null) " -O ${toString mdevd.nlgroups}"
    + lib.optionalString mdevd.debug " -v 3";

  # One-shot helpers are regular finix tasks whose command is just a script;
  # run them natively under dinit.
  taskService =
    name: extra:
    {
      type = "scripted";
      command = tasks.${name}.command;
      restart = false;
      "log-type" = "buffer";
    }
    // extra;

  mdevdDeps = [ "tmpfiles" ];
  mdevdWaits = lib.optional (tasks ? modprobe) "rcboot";
  deviceWait =
    lib.optionals mdevd.enable [ "mdevd-coldplug" ] ++ lib.optionals udev.enable [ "udev-settle" ];

  # Like deviceWait, but only waits for the coldplug *trigger*; used by
  # plymouth-start, which only needs the DRM device (and waits for that
  # specific device itself instead of for the whole coldplug to settle).
  deviceTriggerWait =
    lib.optionals mdevd.enable [ "mdevd-coldplug" ] ++ lib.optionals udev.enable [ "udev-trigger" ];

  # Everything greetd needs before it can hand the DRM device to the greeter.
  # The boot splash stays up until this is ready, then quits back to back with
  # greetd (see plymouth-quit below).
  greetdPrelude =
    dbusUnit
    ++ seatdDeps
    ++ elogindDeps
    ++ polkitDeps
    ++ lib.optional accounts.enable "accounts-daemon"
    # Waiting for the coldplug here is not just ordering: the greeter session's
    # PAM/elogind setup applies device ACLs and was measured to take ~5s while
    # udevd is still coldplugging, versus ~1s once it has settled.
    ++ deviceWait
    ++ [ "drm-ready" "local-fs" ];
  dbusDeps = [ "tmpfiles" ];
  dbusWaits = lib.optional (tasks ? suid-sgid-wrappers) "suid-sgid-wrappers";
  gettyDeps = [
    "tmpfiles"
    "hostname"
  ];

  # Serial consoles must keep the 115200 baud used by the kernel console,
  # otherwise agetty would re-configure the UART and break the console.
  gettyCommand =
    tty:
    if getty.package != null then
      "${lib.getExe getty.package} ${lib.escapeShellArgs getty.extraArgs} ${tty}"
    else
      "${pkgs.util-linux}/bin/agetty --noclear --login-program ${config.programs.shadow.package}/bin/login ${lib.escapeShellArgs getty.extraArgs} ${tty}${lib.optionalString (lib.hasPrefix "ttyS" tty) " 115200"}";

  # Aggressive getty restart matches what finit does for a managed tty.
  gettyService = tty: {
    type = "process";
    command = gettyCommand tty;
    depends-on = gettyDeps;
    # login/PAM works without dbus, but starting it early avoids races with
    # session helpers; waits-for does not block boot if a service is slow.
    waits-for = [ "local-target" ] ++ dbusUnit ++ elogindDeps;
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  # Chimera-style ordering sentinels: `internal` services (no process) that
  # mark boot milestones, so consumers depend on one target instead of listing
  # every prerequisite themselves.
  taskOpt = n: lib.optional (tasks ? ${n}) n;
  earlyTargetDeps = [
    "tmpfiles"
    "local-fs"
    "nix-store-perms"
    "rcboot"
    "hostname"
  ];
  localTargetDeps =
    [ "early-target" ]
    ++ lib.optionals udev.enable [ "udev-settle" ]
    ++ taskOpt "suid-sgid-wrappers";
  loginTargetDeps =
    [ "local-target" "drm-ready" ] ++ dbusUnit ++ elogindDeps ++ polkitDeps
    ++ lib.optional accounts.enable "accounts-daemon"
    ++ lib.optional cfg.turnstile.enable "turnstiled";

  gettyServices = lib.listToAttrs (
    map (tty: {
      name = "getty-${tty}";
      value = gettyService tty;
    }) getty.ttys
  );
in
{
  config = lib.mkIf cfg.enable {
    environment.systemPackages = lib.optional udev.enable udev.package;

    # Chimera/KaOS style rcboot: the trivial early oneshots run as one
    # scripted service instead of one dinit service each.
    dinit.tasks.hostname = {
      command = "${pkgs.nettools}/bin/hostname -F /etc/hostname";
    };

    dinit.taskGroups.rcboot = [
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
        # finix's tmpfiles rules are data, not a service definition; the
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

      (lib.optionalAttrs (tasks ? suid-sgid-wrappers) {
        suid-sgid-wrappers = taskService "suid-sgid-wrappers" { depends-on = [ "local-fs" ]; };
      })

      (lib.mkIf mdevd.enable {
        mdevd = {
          type = "process";
          command = mdevdCommand;
          depends-on = mdevdDeps;
          waits-for = mdevdWaits;
          # mdevd -D 4 writes a line to fd 4 once the netlink socket is up.
          "ready-notification" = "pipefd:4";
          restart = true;
          "restart-delay" = 1;
          "log-type" = "buffer";
        };

        mdevd-coldplug = {
          type = "scripted";
          command = coldplugCommand;
          depends-on = [ "mdevd" ];
          restart = false;
          "log-type" = "buffer";
        };
      })

      (lib.mkIf udev.enable {
        udevd = {
          type = "process";
          command = "${udev.package}/bin/udevd --ready-notify=4" + lib.optionalString udev.debug " --debug";
          depends-on = [ "tmpfiles" ];
          "ready-notification" = "pipefd:4";
          restart = true;
          "restart-delay" = 1;
          "log-type" = "buffer";
        };

        udev-trigger = {
          type = "scripted";
          command = "${udev.package}/bin/udevadm trigger --action=add";
          depends-on = [ "udevd" ];
          restart = false;
          "log-type" = "buffer";
        };

        udev-settle = {
          type = "scripted";
          command = "${udev.package}/bin/udevadm settle";
          depends-on = [ "udev-trigger" ];
          restart = false;
          "log-type" = "buffer";
        };
      })

      # The greeter needs the display device, not the whole udev coldplug
      # (which waits for GPU/network firmware and can take seconds).  Bounded
      # and never fatal: greetd starts even if no DRM device shows up.
      {
        drm-ready = {
          type = "scripted";
          command = pkgs.writeShellScript "drm-ready" ''
            drm_ready() {
              for _card in /sys/class/drm/card[0-9]*; do
                case "$(${pkgs.coreutils}/bin/readlink -f "$_card/device/driver" 2>/dev/null || true)" in
                  */simpledrm) continue ;;
                esac
                [ -e "$_card/dev" ] || continue
                _dev=$(${pkgs.coreutils}/bin/cat "$_card/dev" 2>/dev/null) || continue
                [ -n "$_dev" ] || continue
                ${lib.optionalString udev.enable ''[ -e "/run/udev/data/c$_dev" ] || continue''}
                return 0
              done
              return 1
            }
            _i=0
            while ! drm_ready; do
              _i=$((_i + 1))
              [ "$_i" -ge 80 ] && break
              ${pkgs.coreutils}/bin/sleep 0.1
            done
            exit 0
          '';
          depends-on = deviceTriggerWait;
          restart = false;
          "log-type" = "buffer";
        };
      }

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
          # finit service in modules/services/polkit does the same.
          command = "${polkit.package.out}/lib/polkit-1/polkitd --no-debug --replace${lib.optionalString polkit.debug " --log-level=debug"}";
          depends-on = dbusUnit;
          "smooth-recovery" = true;
          "log-type" = "buffer";
        };
      })

      (lib.mkIf plymouth.enable {
        # Stage-2 splash (modeled on eweOS's dinit integration: a scripted
        # service that starts plymouthd and shows the splash, plus a separate
        # quit step).  The scripted initrd has no udev, so plymouth is started
        # here instead: wait for the DRM device (i915 is loaded by udev from
        # the PCI add event) and for udev to initialize it, then paint.
        plymouth-start = {
          type = "scripted";
          command = pkgs.writeShellScript "plymouth-start" ''
            ${pkgs.coreutils}/bin/mkdir -p /run/plymouth
            # stage 1 may have started the daemon already (dinit.initrd.plymouth)
            if [ -e /run/plymouth/pid ] && ${pkgs.procps}/bin/kill -0 "$(${pkgs.coreutils}/bin/cat /run/plymouth/pid)" 2>/dev/null; then
              echo "plymouth: daemon already running (from the initrd)" >&2
              ${plymouth.package}/bin/plymouth --show-splash >/dev/null 2>&1 || true
              exit 0
            fi
            # Start the daemon as early as possible: plymouth's device manager
            # picks up DRM devices through udev events, so waiting for a
            # specific (non-simpledrm) card here is counter-productive --
            # creating the renderer right after the card's udev event proved
            # racy (no display, black screen).  Just make sure some card node
            # exists so the daemon has something to enumerate.
            _i=0
            while [ "$_i" -lt 50 ] && [ ! -e /dev/dri/card0 ] && [ ! -e /dev/dri/card1 ] && [ ! -e /dev/dri/card2 ]; do
              ${pkgs.coreutils}/bin/sleep 0.1
              _i=$((_i + 1))
            done
            if [ ! -e /dev/dri/card0 ] && [ ! -e /dev/dri/card1 ]; then
              echo "plymouth-start: no DRM device yet" >&2
              exit 0
            fi
            ${plymouth.package}/bin/plymouthd --mode=boot --pid-file=/run/plymouth/pid || exit 0
            ${plymouth.package}/bin/plymouth --show-splash || true
          '';
          # only the coldplug trigger: the theme lives in /nix/store (mounted
          # by the initrd) and /etc/plymouth exists after activation, so
          # waiting for local-fs (and with it the whole udev settle) would
          # only delay the splash.
          depends-on = deviceTriggerWait;
          restart = false;
          "log-type" = "buffer";
        };

        # Kept out of boot.d while greetd is enabled: greetd starts it just
        # before the greeter needs the DRM device (plymouthd holds DRM master
        # until it quits).  It waits for everything greetd waits for, so the
        # splash covers the whole boot instead of dying right after local-fs.
        # --retain-splash leaves the last frame in the framebuffer: the
        # greeter compositor draws over the splash instead of over console
        # text, so there is no text or black flash before the greeter.
        #
        # With greetd disabled (console profile) it runs from boot.d and must
        # restore the text console, otherwise the splash would sit on tty1
        # forever.
        # Start the shutdown splash as soon as the greeter has released the
        # DRM device.  dinit has only one shutdown hook and it runs at the very
        # end (after all services stopped), which leaves the splash visible for
        # a fraction of a second; a service whose stop-command starts plymouthd
        # covers the whole remaining rollback instead.  greetd waits-for this
        # service, so greetd stops first (taking the greeter compositor with
        # it) and this stop-command runs right afterwards.
        plymouth-shutdown = {
          type = "scripted";
          command = pkgs.writeShellScript "plymouth-shutdown-start" "exit 0";
          stop-command = pkgs.writeShellScript "plymouth-shutdown-stop" ''
            _log=/persistent/shutdown-splash.log
            _now() { ${pkgs.coreutils}/bin/date +%s.%N; }
            { echo "stop-command start $(_now)"; } >> "$_log" 2>/dev/null || true
            ${pkgs.coreutils}/bin/mkdir -p /run/plymouth
            # The VT text buffer still holds the early boot messages (printed
            # before loglevel=3 took effect); repainting it when the compositor
            # dies is the text that shows up during shutdown.  Clear the
            # console before plymouth takes the display.
            printf '\033c' > /dev/tty1 2>/dev/null || true
            # Kill any remaining login session now instead of waiting for
            # dinit's shutdown to reap it: its compositor holds DRM master and
            # would otherwise keep the splash from starting.
            ${pkgs.elogind}/bin/loginctl terminate-seat seat0 >> "$_log" 2>&1 || true
            # Wait until whoever owns the display (the greeter or a session
            # compositor) has released the DRM device; a daemon started while
            # it is busy would never manage to activate its renderer.
            _i=0
            while [ "$_i" -lt 80 ]; do
              if [ ! -e /dev/dri/card1 ] || ! ${pkgs.psmisc}/bin/fuser -s /dev/dri/card1 2>/dev/null; then
                break
              fi
              ${pkgs.coreutils}/bin/sleep 0.05
              _i=$((_i + 1))
            done
            echo "drm wait done ($_i) $(_now)" >> "$_log" 2>/dev/null || true
            if [ -e /dev/dri/card1 ] && ${pkgs.psmisc}/bin/fuser -s /dev/dri/card1 2>/dev/null; then
              # still owned by someone (e.g. a logged-in session): dinit's
              # shutdown hook will start the splash once processes are gone
              echo "drm still busy, leaving the splash to the hook" >> "$_log" 2>/dev/null || true
              exit 0
            fi
            if [ -e /run/plymouth/pid ] && ${pkgs.procps}/bin/kill -0 "$(${pkgs.coreutils}/bin/cat /run/plymouth/pid)" 2>/dev/null; then
              echo "daemon already running" >> "$_log" 2>/dev/null || true
              exit 0
            fi
            ${plymouth.package}/bin/plymouthd --mode=shutdown --pid-file=/run/plymouth/pid || exit 0
            echo "plymouthd started $(_now)" >> "$_log" 2>/dev/null || true
            ${plymouth.package}/bin/plymouth --show-splash || true
            echo "show-splash returned $(_now)" >> "$_log" 2>/dev/null || true
            exit 0
          '';
          restart = false;
          "log-type" = "buffer";
        };

        plymouth-quit = {
          enable = !greetd.enable;
          type = "scripted";
          command = pkgs.writeShellScript "plymouth-quit" ''
            # never hang the boot if the daemon stops answering: greetd
            # waits-for this service
            ${pkgs.coreutils}/bin/timeout 5 ${plymouth.package}/bin/plymouth quit${lib.optionalString greetd.enable " --retain-splash"} 2>/dev/null || true
            # last resort if the daemon is wedged: the greeter needs DRM
            i=0
            while [ "$i" -lt 20 ] && ${pkgs.procps}/bin/pgrep -x plymouthd >/dev/null 2>&1; do
              i=$((i + 1))
              ${pkgs.coreutils}/bin/sleep 0.1
            done
            ${pkgs.procps}/bin/pkill -x plymouthd 2>/dev/null || true
            # temporary: expose plymouthd's stream trace for debugging
            if [ -r /run/plymouth/trace.log ]; then
              ${pkgs.coreutils}/bin/cp /run/plymouth/trace.log /run/plymouth/trace-public.log 2>/dev/null || true
              ${pkgs.coreutils}/bin/chmod 0644 /run/plymouth/trace-public.log 2>/dev/null || true
            fi
            exit 0
          '';
          depends-on = [ "plymouth-start" ];
          # keep the splash animating until the rest of the boot is done;
          # greetd (which waits-for this service) then starts immediately
          # after the daemon has released the DRM device
          waits-for =
            lib.optionals greetd.enable (
              [ "login-target" ] ++ lib.optional cfg.turnstile.enable "turnstiled"
            );
          restart = false;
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
          depends-on = dbusUnit;
          waits-for = polkitDeps;
          restart = true;
          "restart-delay" = 1;
          "log-type" = "buffer";
        };
      })

      (lib.mkIf rtkit.enable {
        rtkit-daemon = {
          type = "process";
          command = "${rtkit.package}/libexec/rtkit-daemon" + lib.optionalString rtkit.debug " --debug";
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
          depends-on = dbusUnit ++ lib.optional cfg.turnstile.enable "turnstiled";
          waits-for =
            [ "login-target" ]
            ++ lib.optionals plymouth.enable [
              "plymouth-quit"
              "plymouth-shutdown"
            ];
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
