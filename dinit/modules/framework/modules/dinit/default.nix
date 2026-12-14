{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.dinit;

  # cgroup values are interpolated into the stage-2 script; reject shell
  # metacharacters at build time.  Kernel-format numbers/suffixes and systemd
  # style percentages are allowed (e.g. "4G", "50%", "max").
  cgroupValueType = lib.types.strMatching "[A-Za-z0-9_.%+-]+";
  cgroupIoValueType = lib.types.strMatching "[A-Za-z0-9 _.,:=%+-]+";

  # dinit-service(5) accepts both `key = value` and `key: value`.  Values that
  # may occur more than once (depends-on, waits-for, env-file, ...) are written
  # with the colon form; everything else uses `=`.
  render =
    attrs:
    lib.concatStrings (
      lib.mapAttrsToList (
        k: v:
        if k == "enable" then
          ""
        else if lib.isList v then
          lib.concatMapStrings (x: "${k}: ${toString x}\n") v
        else
          "${k} = ${if lib.isBool v then (if v then "true" else "false") else toString v}\n"
      ) attrs
    );

  # One-shot tasks merged into a single service per group (see taskGroups).
  groupedTaskNames = lib.concatLists (lib.attrValues cfg.taskGroups);
  ungroupedTasks = lib.filterAttrs (n: _: !(lib.elem n groupedTaskNames)) cfg.tasks;
  taskGroupServices = lib.mapAttrs (
    group: names:
    {
      type = "scripted";
      command = pkgs.writeShellScript "dinit-task-group-${group}" (
        lib.concatMapStrings (n: ''
          ${cfg.tasks.${n}.command}
        '') (lib.filter (n: cfg.tasks ? ${n}) names)
      );
      depends-on = [ "tmpfiles" ];
      restart = false;
      "log-type" = "buffer";
    }
  ) cfg.taskGroups;

  # One-shot tasks (sysctl, tmpfiles, modprobe, ...).  Only dinit settings are
  # carried over; legacy keys such as conditions/runlevel are dropped.
  taskServices = lib.mapAttrs (
    name: task:
    {
      type = "scripted";
      # tasks come from the old task DSL and may use shell syntax such as
      # redirections; dinit executes commands directly, so wrap them.
      command = pkgs.writeShellScript "dinit-task-${name}" ''
        ${task.command}
      '';
      restart = false;
      "log-type" = "buffer";
    }
    // lib.optionalAttrs (task ? depends-on) {
      depends-on = if lib.isList task.depends-on then task.depends-on else [ task.depends-on ];
    }
    // lib.optionalAttrs (task ? user) { "run-as" = task.user; }
    // lib.optionalAttrs (task ? env-file) { "env-file" = task.env-file; }
    // lib.optionalAttrs (task ? "working-dir") { "working-dir" = task."working-dir"; }
    // lib.optionalAttrs (task ? "start-timeout") { "start-timeout" = task."start-timeout"; }
    // lib.optionalAttrs (task ? "stop-timeout") { "stop-timeout" = task."stop-timeout"; }
    // lib.optionalAttrs (task ? restart) { inherit (task) restart; }
    # Ordering hints: tasks such as home-activate need to run before tmpfiles
    # (which checks /home ownership) and may wait on specific services.
    // lib.optionalAttrs (task ? before) {
      before = if lib.isList task.before then task.before else [ task.before ];
    }
    // lib.optionalAttrs (task ? "waits-for") {
      "waits-for" = if lib.isList task."waits-for" then task."waits-for" else [ task."waits-for" ];
    }
  ) ungroupedTasks;

  # `enable = false` keeps the service file around (so it can be started
  # manually) but does not pull it into boot.d.
  enabled = lib.filterAttrs (_: s: s.enable or true) services;

  # After the old free-form service schema was removed, a missing `type` is
  # no longer filled in with a default.  dinit then ignores `command` for the
  # resulting (internal) service, so catch this at evaluation time.
  missingServiceTypes =
    lib.filter (n: !(cfg.services.${n} ? type)) (lib.attrNames cfg.services)
    ++ lib.filter (n: !(cfg.userServices.${n} ? type)) (lib.attrNames cfg.userServices);

  # dinit --system starts the `boot` service, which in turn starts everything
  # symlinked into boot.d (the same convention KaOS/Chimera use).
  # Chimera-style device waits: a scripted service per configured device that
  # blocks until the node exists, so consumers can `depends-on` it.
  deviceWaitServices = lib.mapAttrs' (
    name: device:
    lib.nameValuePair "device-wait-${name}" {
      type = "scripted";
      command = pkgs.writeShellScript "dinit-device-wait-${name}" ''
        while [ ! -e ${lib.escapeShellArg device} ]; do ${pkgs.coreutils}/bin/sleep 0.1; done
      '';
      restart = false;
      "log-type" = "buffer";
    }
  ) cfg.deviceWaits;

  services =
    taskServices
    // taskGroupServices
    // cfg.services
    // deviceWaitServices
    // {
      boot = {
        type = "internal";
        "waits-for.d" = "/etc/dinit.d/boot.d";
      };
    };

  # systemd gives every service its own cgroup; dinit does not.  Give every
  # service with a process an explicit /system/<name> cgroup, created by stage
  # 2, and let `dinit.cgroups` apply resource limits to the same paths.
  serviceCgroup =
    name: s:
    # The per-user dinit manager is spawned by turnstiled.  The PAM
    # session-cgroup hook in user.nix moves that manager (and its children)
    # from the root cgroup into the logind session cgroup.  Keeping
    # turnstiled itself outside /system/<name> preserves that assumption;
    # otherwise the manager starts in /system/turnstiled and the hook never
    # sees it (logind then cannot map the user manager to the session).
    if name == "turnstiled" || s ? "run-in-cgroup" || !(s ? command) then
      s
    else
      s // { "run-in-cgroup" = "/system/${name}"; };

  servicesWithCgroups = lib.mapAttrs serviceCgroup services;

  # With dinit.logDir set, services that do not choose their own logfile get
  # a persistent file log instead of the in-memory buffer (there is no
  # journald here).  Internal services and ones with an explicit logfile keep
  # whatever they configured.
  stampLog =
    name: s:
    if cfg.logDir == null || s ? logfile || !(s ? command) then
      s
    else
      s
      // {
        log-type = "file";
        logfile = "${cfg.logDir}/${name}.log";
        logfile-permissions = "0644";
      };

  loggedServices = lib.mapAttrs stampLog servicesWithCgroups;

  files = lib.mapAttrs (n: s: pkgs.writeText "dinit-${n}" (render s)) loggedServices;

  dir = pkgs.runCommand "dinit-services" { } ''
    mkdir -p $out/boot.d
    ${lib.concatStrings (lib.mapAttrsToList (n: f: "cp ${f} $out/${n}\n") files)}
    ${lib.concatStrings (
      lib.mapAttrsToList (n: _: "ln -s ../${n} $out/boot.d/${n}\n") (lib.removeAttrs enabled [ "boot" ])
    )}
    find $out -type f -exec chmod 0644 {} +
    find $out -type d -exec chmod 0755 {} +
  '';

  # Validate every generated service description with dinit's own parser.
  # This catches syntax errors and unknown keys that Nix-level evaluation
  # cannot see.
  dinitCheck = pkgs.runCommand "dinit-check" { nativeBuildInputs = [ cfg.package ]; } ''
    mkdir -p $out
    # Validate a copy with runtime-only references neutralised: the build
    # sandbox has no /etc/passwd entry for run-as, no env-file/workdir/log
    # directories, and boot's waits-for.d points at /etc.  Syntax, values,
    # dependencies and cycles are still checked by dinit's own parser.
    checkdir=$(mktemp -d)
    cp -r ${dir}/. "$checkdir/"
    chmod -R u+w "$checkdir"
    for f in "$checkdir"/*; do
      [ -f "$f" ] || continue
      sed -i \
        -e '/^run-as =/d' \
        -e '/^env-file =/d' \
        -e '/^working-dir =/d' \
        -e '/^logfile =/d' \
        -e '/^logfile-permissions =/d' \
        -e 's/^log-type = file$/log-type = buffer/' "$f"
    done
    sed -i "s|^waits-for.d = /etc/dinit.d/boot.d$|waits-for.d = $checkdir/boot.d|" "$checkdir/boot"
    dinit-check --services-dir "$checkdir" > $out/report.txt 2>&1
  '';

  # cgroup v2 resource limits, created before dinit starts: dinit moves
  # processes into existing cgroups but never creates them.  This lives in a
  # standalone script so `nrs switch` can reconcile the tree without a reboot.
  cgroupValues = lib.attrValues cfg.cgroups;
  cgroupControllers =
    lib.optional (
      lib.any (
        c:
        c.memoryMax != null
        || c.memoryHigh != null
        || c.memoryLow != null
        || c.memoryMin != null
        || c.memorySwapMax != null
        || c.oomGroup
      ) cgroupValues
    ) "memory"
    ++ lib.optional (
      lib.any (c: c.cpuQuota != null || c.cpuWeight != null) cgroupValues
    ) "cpu"
    ++ lib.optional (lib.any (c: c.pidsMax != null) cgroupValues) "pids"
    ++ lib.optional (
      lib.any (c: c.ioWeight != null || c.ioMax != null) cgroupValues
    ) "io";

  cgroupSetup = pkgs.writeShellScript "dinit-cgroup-setup" ''
    set -u
    fail=0
    controllers="${lib.concatStringsSep " " cgroupControllers}"

    cg_mkdir() {
      if ! ${pkgs.coreutils}/bin/mkdir -p "$1"; then
        echo "dinit-cgroup: cannot create $1" >&2
        fail=1
      fi
    }

    cg_enable() {
      [ -n "$controllers" ] || return 0
      for _c in $controllers; do
        if ${pkgs.gnugrep}/bin/grep -qw "$_c" "$1/cgroup.subtree_control" 2>/dev/null; then
          continue
        fi
        if ! printf '+%s\n' "$_c" > "$1/cgroup.subtree_control" 2>/dev/null; then
          echo "dinit-cgroup: cannot enable controller $_c in $1" >&2
          fail=1
        fi
      done
    }

    cg_ensure() {
      # $1 is relative to /sys/fs/cgroup. Controllers must be enabled on
      # every ancestor of the leaf, not only on its immediate parent.
      local _rel="$1" _prefix="" _part _i
      cg_mkdir /sys/fs/cgroup
      cg_enable /sys/fs/cgroup
      IFS='/' read -ra _parts <<< "$_rel"
      for ((_i=0; _i<''${#_parts[@]}-1; _i++)); do
        _part="''${_parts[_i]}"
        _prefix="''${_prefix:+$_prefix/}$_part"
        cg_mkdir "/sys/fs/cgroup/$_prefix"
        cg_enable "/sys/fs/cgroup/$_prefix"
      done
      cg_mkdir "/sys/fs/cgroup/$_rel"
    }

    cg_write() {
      if ! printf '%s\n' "$3" > "/sys/fs/cgroup/$1/$2" 2>/dev/null; then
        echo "dinit-cgroup: cannot write $2 for $1" >&2
        fail=1
      fi
    }

    ${lib.concatStrings (
      lib.mapAttrsToList (
        path: c:
        "  cg_ensure ${lib.escapeShellArg path}\n"
        + lib.optionalString (c.memoryMax != null)
          "  cg_write ${lib.escapeShellArg path} memory.max ${lib.escapeShellArg c.memoryMax}\n"
        + lib.optionalString (c.memoryHigh != null)
          "  cg_write ${lib.escapeShellArg path} memory.high ${lib.escapeShellArg c.memoryHigh}\n"
        + lib.optionalString (c.memoryLow != null)
          "  cg_write ${lib.escapeShellArg path} memory.low ${lib.escapeShellArg c.memoryLow}\n"
        + lib.optionalString (c.memoryMin != null)
          "  cg_write ${lib.escapeShellArg path} memory.min ${lib.escapeShellArg c.memoryMin}\n"
        + lib.optionalString (c.memorySwapMax != null)
          "  cg_write ${lib.escapeShellArg path} memory.swap.max ${lib.escapeShellArg c.memorySwapMax}\n"
        + lib.optionalString (c.cpuQuota != null)
          "  cg_write ${lib.escapeShellArg path} cpu.max ${lib.escapeShellArg "${toString (c.cpuQuota * 1000)} 100000"}\n"
        + lib.optionalString (c.cpuWeight != null)
          "  cg_write ${lib.escapeShellArg path} cpu.weight ${toString c.cpuWeight}\n"
        + lib.optionalString (c.pidsMax != null)
          "  cg_write ${lib.escapeShellArg path} pids.max ${toString c.pidsMax}\n"
        + lib.optionalString (c.ioWeight != null)
          "  cg_write ${lib.escapeShellArg path} io.weight ${toString c.ioWeight}\n"
        + lib.optionalString (c.ioMax != null)
          "  cg_write ${lib.escapeShellArg path} io.max ${lib.escapeShellArg c.ioMax}\n"
        + lib.optionalString c.oomGroup
          "  cg_write ${lib.escapeShellArg path} memory.oom.group 1\n"
      ) cfg.cgroups
    )}
    ${lib.concatStrings (
      lib.mapAttrsToList (
        _name: s:
        lib.optionalString (s ? "run-in-cgroup") ''
          cg_mkdir ${lib.escapeShellArg ("/sys/fs/cgroup/" + lib.removePrefix "/" s."run-in-cgroup")}
        '' + "\n"
      ) servicesWithCgroups
    )}
    exit "$fail"
  '';

  # Stage-2 entry point.  Stage 1 (modules/dinit/initrd.nix
  # dinit.initrd.enable = false) has already mounted the root filesystem and
  # switch_root'ed into $systemConfig.  Like KaOS/Chimera stage 2,
  # we have to run the activation script before starting the service manager,
  # otherwise /etc (and therefore /etc/dinit.d) does not exist.
  stage2 = pkgs.writeShellScript "dinit-stage2" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.util-linux
        pkgs.gnugrep
        pkgs.gnused
        pkgs.findutils
      ]
    }:/run/current-system/sw/bin:/bin:/sbin

    mountpoint -q /proc || mount -t proc proc /proc
    mountpoint -q /sys || mount -t sysfs sysfs /sys
    mountpoint -q /dev || mount -t devtmpfs devtmpfs /dev

    # dinit has cgroup support; without cgroup2 mounted it logs
    # "could not determine cgroup root path" and skips cgroup handling.
    mkdir -p /sys/fs/cgroup
    mountpoint -q /sys/fs/cgroup || mount -t cgroup2 none /sys/fs/cgroup 2>/dev/null || true

    # sched_ext（scx_lavd / scx_bpfland）在初始化时要求 debugfs；systemd
    # 会按需挂载它，脚本化 stage 2 必须自己挂，否则 scx_loader 报
    # "No debugfs mount found" 并让调度器崩溃退出。
    mkdir -p /sys/kernel/debug
    mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug 2>/dev/null || true

    # wlroots allocates shared-memory buffers in /dev/shm; a devtmpfs-only
    # /dev has no writable shm, which breaks format tables and linux-dmabuf.
    mkdir -p /dev/shm
    mountpoint -q /dev/shm || mount -t tmpfs -o mode=1777,nodev,nosuid,size=50% tmpfs /dev/shm 2>/dev/null || true

    mkdir -p /run /tmp /var /root
    mountpoint -q /run || mount -t tmpfs -o mode=0755 tmpfs /run
    mountpoint -q /tmp || mount -t tmpfs -o mode=1777 tmpfs /tmp

    # elogind/dbus look up /var/run, which must be the same tmpfs as /run.
    rm -rf /var/run
    ln -s /run /var/run
    : > /run/utmp

    # Boot timing markers (read by `boottime`).  /run/boot/greeter is created
    # world-writable so the unprivileged greeter session can timestamp itself.
    mkdir -p /run/boot
    read -r _boot_uptime _ < /proc/uptime 2>/dev/null && echo "$_boot_uptime" > /run/boot/stage2
    install -m 0666 /dev/null /run/boot/greeter 2>/dev/null || true

    # Build the cgroup tree and apply resource limits (dinit only moves
    # processes into existing cgroups). A failure is recorded for
    # dinit-health instead of aborting the boot.
    cgroup_setup_rc=0
    ${cgroupSetup} > /run/cgroup-setup.log 2>&1 || cgroup_setup_rc=$?
    if [ "$cgroup_setup_rc" -ne 0 ]; then
      touch /run/boot/cgroup-setup.failed
      echo "dinit-stage2: cgroup setup failed (see /run/cgroup-setup.log)" > /dev/console
    fi

    # `init=` is reduced by stage 1 to the stage-2 toplevel entry point.
    systemConfig=
    for o in $(cat /proc/cmdline); do
      case "$o" in
        init=*) systemConfig=$(dirname "''${o#init=}") ;;
      esac
    done

    echo "<7>dinit-stage2: systemConfig=$systemConfig" > /dev/kmsg 2>/dev/null || true

    ${cfg.stage2PreActivation}

    if [ -n "$systemConfig" ] && [ -x "$systemConfig/activate" ]; then
      # The activation script prints "setting up /etc..." (and possibly
      # warnings); a console write would bind fbcon and paint text over the
      # splash, so keep its output in a log and only show failures.
      if ! "$systemConfig/activate" >/run/activate.log 2>&1; then
        echo "dinit-stage2: activation failed" > /dev/console
        ${pkgs.coreutils}/bin/tail -n 10 /run/activate.log > /dev/console 2>/dev/null || true
        touch /run/boot/activation.failed
      else
        rm -f /run/boot/activation.failed
      fi
    else
      echo "dinit-stage2: no activation script, /etc will be incomplete" > /dev/console
      touch /run/boot/activation.failed
    fi

    read -r _boot_uptime _ < /proc/uptime 2>/dev/null && echo "$_boot_uptime" > /run/boot/activate

    if [ -n "$systemConfig" ]; then
      ln -sfn "$systemConfig" /run/current-system
      ln -sfn "$systemConfig" /run/booted-system
      # /run is tmpfs, so the only durable reference to the booted system
      # used to be the init= on the kernel command line.  A nix-collect-garbage
      # run (the weekly cron job) would then delete the store path the boot
      # entry points at and leave the machine unbootable.  Keep a GC root in
      # /nix, which is on the persistent partition.
      mkdir -p /nix/var/nix/gcroots
      ln -sfn "$systemConfig" /nix/var/nix/gcroots/dinit-system
    fi

    # dinit 的 shutdown helper 会用 /bin/umount -a -r 和 /sbin/swapoff -a
    # 做最后的卸载；NixOS 的 /bin 只有 sh，所以补上这两个链接。shutdown
    # hook 末尾返回非 0 时，helper 就会在 splash 还开着的时候执行它们。
    mkdir -p /sbin
    ln -sfn ${pkgs.util-linux}/bin/umount /bin/umount
    ln -sfn ${pkgs.util-linux}/bin/swapoff /sbin/swapoff

    ${cfg.stage2Commands}

    # Anything in /etc/fstab that the initramfs did not mount (and that needs
    # the device manager, e.g. by-uuid paths) is mounted by the local-fs
    # service once the device manager has coldplugged.

    # Rescue shell: add dinit.rescue to the kernel command line.
    case " $(cat /proc/cmdline) " in
      *" dinit.rescue "*)
        echo "dinit-stage2: rescue shell (dinit.rescue)" > /dev/console
        exec ${pkgs.bashInteractive}/bin/bash -i
        ;;
    esac

    # dinit refuses to start without its env file; provide a sane fallback for
    # the (unsupported) case where activation did not create one.
    if [ ! -e /etc/dinit/environment ]; then
      mkdir -p /etc/dinit
      echo "PATH=/run/current-system/sw/bin:/bin:/sbin" > /etc/dinit/environment
    fi

    read -r _boot_uptime _ < /proc/uptime 2>/dev/null && echo "$_boot_uptime" > /run/boot/dinit
    echo "<7>dinit-stage2: handing PID 1 to dinit" > /dev/kmsg 2>/dev/null || true

    ${lib.optionalString (cfg.logDir != null) ''
      mkdir -p ${cfg.logDir}
    ''}

    # --quiet keeps dinit's own "service started" lines off the console (they
    # are still in the --log-file); a console write would bind fbcon and paint
    # text over the splash.
    # dinit's own messages go to --log-file, but the `shutdown(8)` helper it
    # execs writes to stdout ("Executing shutdown hook..."), which would land on
    # /dev/console and show text over the shutdown splash.
    # dinit_* kernel parameters (Chimera convention): the boot menu can
    # temporarily change quiet mode and logging without rebuilding.
    _dinit_quiet=--quiet
    _dinit_levels=
    _dinit_logfile=${
      if cfg.logDir != null then "${cfg.logDir}/dinit.log" else "/run/dinit.log"
    }
    for _o in $(cat /proc/cmdline); do
      case "$_o" in
        dinit_quiet=0) _dinit_quiet= ;;
        dinit_quiet=1) _dinit_quiet=--quiet ;;
        dinit_log_level=*) _dinit_levels="$_dinit_levels --log-level ''${_o#*=}" ;;
        dinit_console_level=*) _dinit_levels="$_dinit_levels --console-level ''${_o#*=}" ;;
        dinit_auto_recovery=1) _dinit_levels="$_dinit_levels --auto-recovery" ;;
        dinit_log_file=*) _dinit_logfile="''${_o#*=}" ;;
      esac
    done

    exec ${cfg.package}/bin/dinit --system --system-mgr $_dinit_quiet $_dinit_levels \
      --services-dir /etc/dinit.d --env-file /etc/dinit/environment \
      --socket-path /run/dinitctl --log-file "$_dinit_logfile" >>/run/dinit-console.log 2>&1
  '';

  # systemd-analyze style boot timing.  Stage 1 (initrd/switchroot), stage 2
  # (stage2/activate/dinit), greetd and the greeter session write uptime
  # markers to /run/boot; the boot-timing service appends every service status
  # change to /run/boot/services.log.
  bootTimePkg = pkgs.writeShellScriptBin "boottime" ''
    boot=/run/boot
    mark() {
      if [ -r "$boot/$1" ]; then ${pkgs.coreutils}/bin/cat "$boot/$1"; else echo 0; fi
    }

    initrd=$(mark initrd)
    initrd_mods=$(mark initrd-modules)
    initrd_root=$(mark initrd-root)
    switchroot=$(mark switchroot)
    stage2=$(mark stage2)
    activate=$(mark activate)
    dinit=$(mark dinit)
    greetd=$(mark greetd)
    greeter=$(mark greeter)

    # Boots from an old initrd may lack switchroot; don't show a negative
    # switch_root interval.  The next reboot with the fixed initrd fills it.
    if [ "$switchroot" = "0" ]; then
      echo "  switch_root          (marker missing; reboot with the new initrd)"
      switchroot=$initrd_root
    fi

    if [ "$greeter" = "0" ]; then
      greeter=$(${pkgs.coreutils}/bin/cut -d' ' -f1 /proc/uptime)
    fi

    # Firmware/bootloader times come from the EFI variables systemd-boot and
    # the systemd UKI stub write (microseconds since power-on, stored as
    # UTF-16 text after a 4-byte attribute header).
    efi_usec() {
      _f=
      for _c in /sys/firmware/efi/efivars/"$1"-*; do
        [ -r "$_c" ] && { _f="$_c"; break; }
      done
      [ -n "$_f" ] || return 0
      ${pkgs.coreutils}/bin/dd if="$_f" bs=1 skip=4 2>/dev/null \
        | ${pkgs.coreutils}/bin/tr -d '\000' \
        | ${pkgs.coreutils}/bin/tr -cd '0-9'
    }
    _fw=$(efi_usec LoaderTimeInitUSec)
    _ldr=$(efi_usec LoaderTimeExecUSec)

    fmt() { ${pkgs.gawk}/bin/awk -v a="$1" -v b="$2" -v l="$3" 'BEGIN { printf "  %-19s %7.3fs\n", l, b-a }'; }

    echo "Boot time (dinit):"
    if [ -n "$_fw" ] && [ -n "$_ldr" ]; then
      fmt 0 "$(${pkgs.gawk}/bin/awk -v v="$_fw" 'BEGIN { print v/1000000 }')" "firmware (POST)"
      fmt "$(${pkgs.gawk}/bin/awk -v v="$_fw" 'BEGIN { print v/1000000 }')" "$(${pkgs.gawk}/bin/awk -v v="$_ldr" 'BEGIN { print v/1000000 }')" "bootloader"
    fi
    fmt 0 "$initrd" "kernel + initrd"
    if [ "$initrd_mods" != "0" ]; then
      fmt "$initrd" "$initrd_mods" "  initrd modules"
      fmt "$initrd_mods" "$initrd_root" "  initrd root mount"
      fmt "$initrd_root" "$switchroot" "  switch_root"
    else
      fmt "$initrd" "$switchroot" "stage 1 (initrd)"
    fi
    if [ "$stage2" != "0" ] && [ "$activate" != "0" ]; then
      fmt "$switchroot" "$stage2" "stage 2 mounts"
      fmt "$stage2" "$activate" "activation"
      fmt "$activate" "$dinit" "dinit start"
    else
      fmt "$switchroot" "$dinit" "stage 2 (activate)"
    fi
    fmt "$dinit" "$greetd" "dinit + services"
    fmt "$greetd" "$greeter" "greetd -> greeter"
    echo "  ---------------------------------"
    fmt 0 "$greeter" "total (kernel)"
    if [ -n "$_ldr" ]; then
      ${pkgs.gawk}/bin/awk -v l="$_ldr" -v g="$greeter" 'BEGIN { printf "  %-19s %7.3fs\n", "total (power-on)", l/1000000 + g }'
    fi

    if [ -s "$boot/services.log" ]; then
      echo
      echo "Services (started, seconds since dinit):"
      ${pkgs.gawk}/bin/awk -v d="$dinit" '$3 == "started" { printf "  %6.3f  %s\n", $1-d, $2 }' "$boot/services.log" \
        | ${pkgs.coreutils}/bin/sort -n
    else
      echo
      echo "No per-service timing: /run/boot/services.log is missing"
      echo "(boot-timing service did not run; reboot with the dinit boot markers)."
    fi
  '';
in
{
  imports = [
    ./initrd.nix
    ./services.nix
    ./user.nix
  ];

  options.dinit = {
    enable = lib.mkEnableOption "dinit as stage-2 init";

    initrd = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Replace the stock initramfs with a scripted stage 1 that
          only mounts the root filesystem and switch_roots into dinit.
        '';
      };

      plymouth = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Start plymouthd from the scripted stage 1 so the boot splash covers
          the whole boot, not just stage 2.  The daemon is carried across
          switch_root through a moved /run and is quit in stage 2 right before
          the display manager takes the DRM device.  Requires
          `programs.plymouth.enable`.
        '';
      };

      wipeSubvolumes = lib.mkOption {
        type = lib.types.listOf (
          lib.types.submodule {
            options = {
              device = lib.mkOption {
                type = lib.types.str;
                description = "Block device holding the btrfs subvolume.";
              };
              subvolume = lib.mkOption {
                type = lib.types.str;
                description = "Subvolume that is renamed away and recreated.";
              };
              oldDir = lib.mkOption {
                type = lib.types.str;
                default = "old_roots";
                description = "Directory (inside the btrfs root) that keeps the renamed subvolumes.";
              };
              mountDir = lib.mkOption {
                type = lib.types.str;
                default = "/btrfs_wipe";
                description = "Temporary mount point used by the initrd.";
              };
            };
          }
        );
        default = [ ];
        description = ''
          btrfs subvolumes that are reset before the root filesystem is
          mounted (btrfs-wipe / impermanence style): the old subvolume is
          renamed into {option}`oldDir` with a timestamp, entries older than 14
          days are deleted, and a fresh empty subvolume is created.
        '';
      };

      bindFiles = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = ''
          Mount points of bind-mounted files whose source must be treated as a
          regular file even when it does not exist yet.  Without this, the
          initrd creates a directory at the source and target.  Persistence
          modules that bind individual files should add those targets here.
        '';
      };
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.dinit;
      description = "dinit package to run as PID 1.";
    };

    stage2PreActivation = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = ''
        Shell commands injected into stage 2 before activation.  Needed for
        things activation consumes, such as the hashed user password.
      '';
    };

    stage2Commands = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = ''
        Shell commands injected into stage 2 after activation and before dinit
        starts.  Useful for profile-specific setup such as bind-mounting
        persistent home directories onto a tmpfs /home.
      '';
    };

    services = lib.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
      default = { };
      description = ''
        dinit-service(5) settings, keyed by service name.  List values are
        rendered as repeated `key: value` lines.  `enable = false` keeps the
        service file but leaves it out of boot.d.
      '';
    };

    tasks = lib.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
      default = { };
      description = ''
        One-shot tasks rendered as scripted dinit services (e.g. sysctl,
        modprobe, tmpfiles).  Only {option}`dinit.services` settings are
        honoured; extra attributes are ignored.
      '';
    };

    deviceWaits = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = ''
        Device paths, keyed by name.  Each one produces a
        `device-wait-<name>` scripted service that blocks until the device
        node exists; other services can `depends-on` it.  This is the
        simplified Chimera `device@` equivalent: static devices that exist by
        the time the service manager starts.
      '';
    };

    taskGroups = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      default = { };
      description = ''
        Merge several one-shot tasks into one scripted service per group
        (Chimera/KaOS style `rcboot`): the members' commands run in order in a
        single dinit service instead of one service each.
      '';
    };

    tmpfiles.rules = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Lines for {file}`/etc/tmpfiles.d/dinit.conf`.
      '';
    };

    environment = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = ''
        Extra variables written to {file}`/etc/dinit/environment`, inherited by
        every system service.
      '';
    };

    ttys = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        freeformType = lib.types.attrsOf lib.types.anything;
      });
      default = { };
      description = ''
        Declarative virtual-terminal descriptions.  Kept so modules that
        describe VTs keep evaluating; dinit's getty service uses
        {option}`services.getty`.
      '';
    };

    legacy = {
      services = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          freeformType = lib.types.attrsOf lib.types.anything;
        });
        default = { };
        description = ''
          Unported service-manager definitions carried over from the framework.  They
          are deliberately inert: the services the system actually runs are
          declared in {option}`dinit.services`.
        '';
      };
      run = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          freeformType = lib.types.attrsOf lib.types.anything;
        });
        default = { };
        description = "Inert, see {option}`dinit.legacy.services`.";
      };
      settings = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Inert, see {option}`dinit.legacy.services`.";
      };
      readiness = lib.mkOption {
        type = lib.types.anything;
        default = null;
        description = "Inert, see {option}`dinit.legacy.services`.";
      };
      runlevel = lib.mkOption {
        type = lib.types.anything;
        default = null;
        description = "Inert, see {option}`dinit.legacy.services`.";
      };
    };

    failOnLegacyServices = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Fail the build when a module still contributes an inert
        `dinit.legacy.services` entry.  Host configurations set this so a
        forgotten systemd-style definition cannot silently do nothing.
      '';
    };

    cgroups = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          memoryMax = lib.mkOption {
            type = lib.types.nullOr cgroupValueType;
            default = null;
            description = "MemoryMax：memory.max 值（如 \"2G\"）。";
          };
          memoryHigh = lib.mkOption {
            type = lib.types.nullOr cgroupValueType;
            default = null;
            description = "MemoryHigh：memory.high，软限制。";
          };
          memoryLow = lib.mkOption {
            type = lib.types.nullOr cgroupValueType;
            default = null;
            description = "MemoryLow：memory.low，保护值。";
          };
          memoryMin = lib.mkOption {
            type = lib.types.nullOr cgroupValueType;
            default = null;
            description = "MemoryMin：memory.min，硬保护。";
          };
          memorySwapMax = lib.mkOption {
            type = lib.types.nullOr cgroupValueType;
            default = null;
            description = "MemorySwapMax：memory.swap.max。";
          };
          cpuQuota = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
            description = "CPUQuota：百分比（100 = 1 核），写成 cpu.max \"quota 100000\"。";
          };
          cpuWeight = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
            description = "CPUWeight：cpu.weight（1-10000，默认 100）。";
          };
          pidsMax = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
            description = "TasksMax：pids.max 值。";
          };
          ioWeight = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
            description = "IOWeight：io.weight。";
          };
          ioMax = lib.mkOption {
            type = lib.types.nullOr cgroupIoValueType;
            default = null;
            description = "IOReadBandwidthMax 等：io.max，原样写入（如 \"8:0 rbps=104857600\"）。";
          };
          oomGroup = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "OOMPolicy：memory.oom.group，超内存时整组一起杀。";
          };
        };
      });
      default = { };
      description = "cgroup v2 资源限制，键是相对 /sys/fs/cgroup 的路径（如 system/sshd）。字段对应 systemd 的 MemoryMax/MemoryHigh/MemoryLow/MemoryMin/MemorySwapMax/CPUQuota/CPUWeight/TasksMax/IOWeight/IOReadBandwidthMax/OOMPolicy；stage 2 在 dinit 启动前建树并写入。";
    };

    logDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Directory for persistent per-service log files.  When set, the
        system manager logs every service that does not set its own `logfile`
        to `''${logDir}/''${service}.log` (and its own messages to
        `''${logDir}/dinit.log`) instead of keeping them in the in-memory
        buffer, where they would be lost on reboot.
      '';
    };

    userLogDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Like {option}`dinit.logDir`, but for the per-user manager.  The
        directory must be writable by the user.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    boot.init = lib.mkForce stage2;
    system.build.dinitServices = dir;
    system.build.dinitCgroupSetup = cgroupSetup;
    system.build.dinitCheck = dinitCheck;
    # Fail the build (instead of the boot) when a rendered service refers to
    # an env-file that no module creates or to a service that does not exist.
    # Task-group typos, colliding generated service names, ordering cycles and
    # malformed cgroup paths are also rejected before a reboot can hit them.
    assertions =
      let
        names = lib.attrNames services;
        envOk =
          svc:
          let
            p = svc."env-file" or null;
          in
          p == null || !(lib.hasPrefix "/etc/" p) || config.environment.etc ? ${lib.removePrefix "/etc/" p};
        refsOf =
          svc:
          lib.toList (svc."depends-on" or [ ])
          ++ lib.toList (svc."waits-for" or [ ])
          ++ lib.toList (svc."before" or [ ])
          ++ lib.toList (svc."after" or [ ]);
        missingRefs = svc: lib.filter (d: !(lib.elem d names)) (refsOf svc);
        depsOk = svc: missingRefs svc == [ ];

        taskNames = lib.attrNames taskServices;
        groupNames = lib.attrNames taskGroupServices;
        serviceNames = lib.attrNames cfg.services;
        deviceWaitNames = lib.attrNames deviceWaitServices;
        overlap = a: b: lib.filter (x: lib.elem x b) a;
        duplicateNames = lib.unique (
          overlap taskNames groupNames
          ++ overlap taskNames serviceNames
          ++ overlap groupNames serviceNames
          ++ overlap deviceWaitNames (taskNames ++ groupNames ++ serviceNames)
          ++ lib.filter (x: x == "boot") (taskNames ++ groupNames ++ serviceNames ++ deviceWaitNames)
        );

        taskGroupMembers = lib.concatLists (lib.attrValues cfg.taskGroups);
        missingTaskGroupMembers = lib.unique (
          lib.filter (n: !(cfg.tasks ? ${n})) taskGroupMembers
        );
        duplicateTaskGroupMembers = lib.unique (
          lib.filter (
            n: lib.length (lib.filter (x: x == n) taskGroupMembers) > 1
          ) taskGroupMembers
        );

        # Hard ordering edges only.  waits-for is intentionally soft in dinit;
        # depends-on, before and after must not form a cycle.
        edgeContributions = lib.concatMap (
          n:
          let
            s = services.${n};
          in
          map (d: { from = d; to = n; }) (
            lib.toList (s."depends-on" or [ ]) ++ lib.toList (s."after" or [ ])
          )
          ++ map (b: { from = n; to = b; }) (lib.toList (s."before" or [ ]))
        ) names;
        directEdges = lib.foldl' (
          acc: e:
          if lib.elem e.from names && lib.elem e.to names then
            acc
            // {
              ${e.from} = lib.unique ((acc.${e.from} or [ ]) ++ [ e.to ]);
            }
          else
            acc
        ) (lib.listToAttrs (map (n: { name = n; value = [ ]; }) names)) edgeContributions;
        reachStep =
          reach:
          lib.mapAttrs (
            n: _:
            lib.unique (
              reach.${n} ++ lib.concatMap (m: reach.${m} or [ ]) reach.${n}
            )
          ) reach;
        reachClosure = lib.foldl' (acc: _: reachStep acc) directEdges (lib.range 1 (lib.length names));
        cycleNodes = lib.filter (n: lib.elem n reachClosure.${n}) names;

        cgroupPathOk =
          p:
          let
            parts = lib.splitString "/" p;
          in
          parts != [ ]
          && lib.all (
            segment:
            segment != ""
            && segment != "."
            && segment != ".."
            && builtins.match "[A-Za-z0-9_.-]+" segment != null
          ) parts;
        badCgroupPaths = lib.filter (p: !(cgroupPathOk p)) (lib.attrNames cfg.cgroups);
      in
      lib.mapAttrsToList (n: s: {
        assertion = envOk s;
        message = "dinit service '${n}': env-file is not provided by environment.etc";
      }) services
      ++ lib.mapAttrsToList (n: s: {
        assertion = depsOk s;
        message = "dinit service '${n}' depends on missing: "
          + lib.concatStringsSep " " (missingRefs s);
      }) services
      ++ [
        {
          assertion = missingTaskGroupMembers == [ ];
          message = "dinit.taskGroups references missing tasks: "
            + lib.concatStringsSep " " missingTaskGroupMembers;
        }
        {
          assertion = duplicateTaskGroupMembers == [ ];
          message = "dinit.taskGroups lists these tasks more than once: "
            + lib.concatStringsSep " " duplicateTaskGroupMembers;
        }
        {
          assertion = duplicateNames == [ ];
          message = "dinit services/tasks/deviceWaits define duplicate names: "
            + lib.concatStringsSep " " duplicateNames;
        }
        {
          assertion = cycleNodes == [ ];
          message = "dinit service ordering has a hard dependency cycle involving: "
            + lib.concatStringsSep " " cycleNodes;
        }
        {
          assertion = badCgroupPaths == [ ];
          message = "dinit.cgroups paths must be relative, non-empty, and shell-safe: "
            + lib.concatStringsSep " " badCgroupPaths;
        }
        {
          assertion = missingServiceTypes == [ ];
          message = "dinit services without an explicit type (command would be ignored): "
            + lib.concatStringsSep " " missingServiceTypes;
        }
        {
          assertion = !(cfg.failOnLegacyServices && (
            cfg.legacy.services != { } || cfg.legacy.run != { } || cfg.legacy.settings != { }
          ));
          message = "dinit.legacy still contains inert definitions: services=["
            + lib.concatStringsSep " " (lib.attrNames cfg.legacy.services)
            + "] run=["
            + lib.concatStringsSep " " (lib.attrNames cfg.legacy.run)
            + "] settings=["
            + lib.concatStringsSep " " (lib.attrNames cfg.legacy.settings)
            + "]";
        }
      ];

    environment.etc."dinit.d".source = dir;
    environment.etc."dinit/cgroup-setup".source = cgroupSetup;
    environment.etc."dinit/environment".text =
      "PATH=/run/current-system/sw/bin:/bin:/sbin\n"
      + lib.concatStrings (lib.mapAttrsToList (k: v: "${k}=${v}\n") cfg.environment);
    environment.etc."tmpfiles.d/dinit.conf".text = lib.concatStrings (
      # /var/tmp 是 FHS 标准目录，flatpak 的 revokefs-fuse 等工具会在里面
      # 建临时目录；btrfs-wipe 之后的 root 子卷里没有它，必须由 tmpfiles 建。
      # 各模块可能重复登记同一路径（例如 /var/log），这里统一去重，避免
      # systemd-tmpfiles 每次启动报 "Duplicate line"。
      map (line: line + "\n") (lib.unique (cfg.tmpfiles.rules ++ [ "d /var/tmp 1777 root root -" ]))
    );
    # dinit's shutdown(8) runs this hook after all services have stopped and
    # just before it performs the poweroff/reboot syscall.  Its own
    # `kill(-1, SIGTERM/SIGKILL)` kills the splash that plymouth-shutdown's
    # stop-command started at the beginning of the rollback, so this hook is
    # where the final splash lives until the syscall.
    environment.etc."dinit/shutdown-hook" = lib.mkIf (config.programs.plymouth.enable or false) {
      mode = "0755";
      text = ''
        #!/bin/sh
        # $1 is one of: poweroff, halt, reboot, soft
        _log=/persistent/shutdown-splash.log
        _now() { ${pkgs.coreutils}/bin/date +%s.%N; }
        _logline() { echo "$* $(_now)" >> "$_log" 2>/dev/null || true; }

        _logline "hook $1 start"

        # 关机诊断：下一次启动后看 /persistent/shutdown-debug.log。
        # 记录 VT 是否被切回文本、控制台缓冲里到底是什么文字、以及 dmesg
        # 里有没有 fbcon takeover。
        {
          echo "== $(${pkgs.coreutils}/bin/date '+%F %T') =="
          echo "active VT: $(${pkgs.coreutils}/bin/cat /sys/class/tty/tty0/active 2>/dev/null)"
          for _v in /sys/class/vtconsole/vtcon*; do
            echo "$_v name=$(${pkgs.coreutils}/bin/cat "$_v/name" 2>/dev/null) bind=$(${pkgs.coreutils}/bin/cat "$_v/bind" 2>/dev/null)"
          done
          echo "-- vt1 buffer --"
          ${pkgs.coreutils}/bin/dd if=/dev/vcs1 bs=1 count=4096 2>/dev/null | ${pkgs.coreutils}/bin/tr '\0' ' '
          echo
          echo "-- dmesg --"
          ${pkgs.util-linux}/bin/dmesg -T | tail -30
        } > /persistent/shutdown-debug.log 2>&1 || true

        # The helper writes its own progress ("Sending TERM/KILL...",
        # "Executing shutdown hook..." ...) to /dev/console; no kernel output
        # may paint over the splash on top of that.
        ${pkgs.util-linux}/bin/dmesg -n 1 2>/dev/null || true

        case "$1" in
          reboot|soft) _mode=reboot ;;
          *) _mode=shutdown ;;
        esac

        if [ -e /run/plymouth/pid ] && ${pkgs.procps}/bin/kill -0 "$(${pkgs.coreutils}/bin/cat /run/plymouth/pid)" 2>/dev/null; then
          # should be rare (the helper kills every process first), but the
          # daemon may have been restarted somehow
          ${config.programs.plymouth.package}/bin/plymouth --show-splash >/dev/null 2>&1 || true
          _logline "hook: splash already up"
          # splash 会一直留到 poweroff，这里只等它画完，不用长睡
          ${pkgs.coreutils}/bin/sleep 0.5
          exit 1
        fi

        # A killed splash leaves the VT in KD_GRAPHICS (nothing is painted);
        # if anything did switch it back to KD_TEXT, wipe the text buffer so
        # the first console write paints a blank screen instead of old logs.
        printf '\033c' > /dev/tty1 2>/dev/null || true
        printf '\033c' > /dev/tty0 2>/dev/null || true

        ${pkgs.coreutils}/bin/mkdir -p /run/plymouth
        ${config.programs.plymouth.package}/bin/plymouthd --mode="$_mode" --pid-file=/run/plymouth/pid || exit 1
        ${config.programs.plymouth.package}/bin/plymouth --show-splash || true
        _logline "hook: splash started"

        # The splash stays on screen after this hook returns: the helper only
        # runs sync() and the reboot syscall, and plymouthd keeps drawing until
        # the machine powers off.  A short settle is enough; the old 2.5s was
        # pure delay on every shutdown.
        ${pkgs.coreutils}/bin/sleep 0.3

        # 返回非 0：dinit 的 shutdown helper 会接着执行
        # /sbin/swapoff -a 和 /bin/umount -a -r。splash 还在屏幕上，
        # 这些命令的输出（helper 写到 /dev/console）被 KD_GRAPHICS 挡住。
        _logline "hook: done (let the helper swapoff/umount)"
        exit 1
      '';
    };

    # the framework's /etc/profile only sources profile.d; unlike NixOS it does not add
    # the system profile to PATH.  Login may also reset PATH to its built-in
    # default, which has no /run/current-system/sw.  Make the system profile
    # win for both login and interactive non-login shells.
    environment.etc."profile.d/00-nixos-dinit-path.sh".text = ''
      case ":''${PATH:-}:" in
        *:/run/current-system/sw/bin:*) ;;
        *) export PATH="/run/current-system/sw/bin:/run/wrappers/bin''${PATH:+:$PATH}" ;;
      esac
    '';
    environment.etc.bashrc.text = lib.mkAfter ''
      case ":''${PATH:-}:" in
        *:/run/current-system/sw/bin:*) ;;
        *) export PATH="/run/current-system/sw/bin:/run/wrappers/bin''${PATH:+:$PATH}" ;;
      esac
    '';

    # login(1) may install its built-in default PATH before PAM runs, and
    # pam_env's DEFAULT would then be ignored.  OVERRIDE always wins, so every
    # PAM session (login, greetd, sshd, su) sees the Nix system profile.
    security.pam.environment.PATH.override = [
      "/run/wrappers/bin"
      "/etc/profiles/per-user/@{PAM_USER}/bin"
      "/run/current-system/sw/bin"
    ];
    environment.systemPackages = [
      (lib.hiPrio cfg.package)
      bootTimePkg
    ];
  };
}
