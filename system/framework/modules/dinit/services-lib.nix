# services*.nix 共享的配置、命令和依赖辅助定义。
{
  config,
  lib,
  pkgs,
}:
let
  cfg = config.dinit;

  # these service modules are opt-in; the dinit module must also evaluate in
  # configurations that do not import them (e.g. a greetd-only desktop).
  mdevd = config.services.mdevd;
  udev = config.services.udev;
  dbus = config.services.dbus;
  getty = config.services.getty or { enable = false; };
  polkit = config.security.polkit or { enable = false; };
  seatd = config.services.seatd or { enable = false; };
  elogind = config.services.logind or { enable = false; };
  greetd = config.services.greetd or { enable = false; };
  accounts = config.services.accounts-daemon or { enable = false; };
  nm = config.networking.networkmanager or { enable = false; };
  rtkit = config.security.rtkit or { enable = false; };
  plymouth = config.boot.plymouth or { enable = false; };

  # 关机时把 VT 钉在 KD_GRAPHICS 的守护进程。dinit 的 shutdown helper 在
  # 最后阶段会先 kill(-1, SIGTERM)，plymouthd 收到 SIGTERM 会调用
  # deactivate_console 把 VT 切回 KD_TEXT；fbcon 随即把控制台缓冲里 helper
  # 自己写的 "Sending TERM/KILL..." 重绘出来——这就是关机时闪出的文字。
  # 这个进程忽略 SIGTERM，每 20ms 重新设置 KD_GRAPHICS，直到 helper 在 1 秒
  # 后发 SIGKILL 把它带走；最后一次 ioctl 留下 graphics 模式，hook 再起新的
  # splash。SIGKILL 不会触发 plymouth 的 deactivate，所以文字不会再出现。
  vtGuard = pkgs.writeCBin "dinit-vt-guard" ''
    #include <fcntl.h>
    #include <linux/kd.h>
    #include <signal.h>
    #include <time.h>
    #include <unistd.h>
    #include <sys/ioctl.h>

    int main(void)
    {
      signal(SIGTERM, SIG_IGN);
      signal(SIGINT, SIG_IGN);
      signal(SIGHUP, SIG_IGN);
      signal(SIGQUIT, SIG_IGN);

      int fd = open("/dev/tty1", O_RDWR | O_CLOEXEC);
      if (fd < 0)
        return 1;

      struct timespec ts = { 0, 20000000 };
      for (;;) {
        ioctl(fd, KDSETMODE, KD_GRAPHICS);
        nanosleep(&ts, NULL);
      }
    }
  '';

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
    ${lib.concatMapStrings (
      fs:
      lib.optionalString (lib.hasPrefix "/dev/" fs.device) "      if [ ! -e ${lib.escapeShellArg fs.device} ] && ! mountpoint -q ${lib.escapeShellArg fs.mountPoint}; then _missing=1; fi\n"
    ) (lib.attrValues config.fileSystems)}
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
          mkdir -p /run/boot
          : > /run/boot/local-fs.failed
        else
          rm -f /run/boot/local-fs.failed
        fi
        # A broken /data or /boot must not take the whole session down.
        exit 0
  '';

  greetdConfig =
    let
      # 由 greeter 会话启动时写入一次时间；/run/boot/greeter 由 stage 2 预先
      # 创建为可写文件。写入失败不能影响 greeter 启动。
      markGreeter =
        pkgs.writeShellScript "greetd-default-session" ''
          if [ -w /run/boot/greeter ] && [ ! -s /run/boot/greeter ]; then
            read -r _boot_uptime _ < /proc/uptime 2>/dev/null \
              && echo "$_boot_uptime" > /run/boot/greeter || true
          fi
          exec ${greetd.settings.default_session.command}
        '';
      settings =
        if greetd.settings ? default_session
        && greetd.settings.default_session ? command
        && builtins.isString greetd.settings.default_session.command then
          lib.recursiveUpdate greetd.settings {
            default_session.command = "${markGreeter}";
          }
        else
          greetd.settings;
    in
    (pkgs.formats.toml { }).generate "greetd.toml" settings;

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
    # dinit 系统没有 systemd-homed / tcb，accounts-daemon 会反复报
    # "couldn't list homed users" 和 "Unable to open /etc/tcb"；这些探测
    # 失败是预期行为，过滤掉以免刷屏，其他错误照常输出。
    exec ${pkgs.accountsservice}/libexec/accounts-daemon \
      2> >(${pkgs.gnugrep}/bin/grep -v -E "couldn't list homed users|Unable to open /etc/tcb" >&2)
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
    ++ [
      "drm-ready"
      "local-fs"
    ];
  dbusDeps = [ "tmpfiles" ];
  dbusWaits = lib.optional (tasks ? suid-sgid-wrappers) "suid-sgid-wrappers";
  gettyDeps = [
    "tmpfiles"
    "hostname"
  ];

  gettyExe =
    if getty.package != null then
      lib.getExe getty.package
    else
      "${pkgs.util-linux}/bin/agetty";

  gettyBaseArgs = [
    "--login-program"
    "${getty.loginProgram}"
    "--issue-file"
    "/etc/issue:/etc/issue.d:/run/issue:/run/issue.d"
  ]
  ++ lib.optional (getty.autologinUser != null && !getty.autologinOnce) [
    "--autologin"
    getty.autologinUser
  ]
  ++ lib.optional (getty.loginOptions != null) [
    "--login-options"
    getty.loginOptions
  ]
  ++ getty.extraArgs;

  gettyCommandFor = extraArgs: tty: "${gettyExe} --noclear --keep-baud ${lib.escapeShellArgs (gettyBaseArgs ++ extraArgs)} ${tty}${lib.optionalString (lib.hasPrefix "ttyS" tty) " 115200"}";

  # Serial consoles must keep the 115200 baud used by the kernel console,
  # otherwise agetty would re-configure the UART and break the console.
  gettyCommand = tty:
    if getty.autologinUser != null && getty.autologinOnce && tty == "tty1" then
      pkgs.writeShellScript "getty-autologin-once" ''
        autologged="/run/agetty.autologged"
        if [ ! -e "$autologged" ]; then
          ${pkgs.coreutils}/bin/touch "$autologged"
          exec ${gettyCommandFor [ "--autologin" getty.autologinUser ] tty}
        fi
        exec ${gettyCommandFor [ ] tty}
      ''
    else
      gettyCommandFor [ ] tty;

  # Aggressive getty restart matches KaOS/Chimera behaviour for a managed tty.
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
    "early-console.target"
    "hostname"
  ]
  ++ lib.optional (config.dinit.services ? nix-store-perms) "nix-store-perms";
  localTargetDeps = [
    "early-target"
  ]
  ++ lib.optionals udev.enable [ "udev-settle" ]
  ++ taskOpt "suid-sgid-wrappers";
  loginTargetDeps = [
    "local-target"
    "drm-ready"
  ]
  ++ dbusUnit
  ++ elogindDeps
  ++ polkitDeps
  ++ lib.optional accounts.enable "accounts-daemon"
  ++ lib.optional cfg.turnstile.enable "turnstiled"
  # 主题模板与 post_hook 依赖 ~/.config 下的 home 文件；home-activate
  # 必须在用户会话/登录目标之前完成。
  ++ lib.filter (n: lib.hasPrefix "home-activate-" n) (lib.attrNames tasks);

  gettyServices = lib.listToAttrs (
    map (tty: {
      name = "getty-${tty}";
      value = gettyService tty;
    }) getty.ttys
  );
in
{
  inherit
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
}
