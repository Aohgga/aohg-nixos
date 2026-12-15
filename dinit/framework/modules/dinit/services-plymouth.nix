# Plymouth 启动画面服务（从 services.nix 拆出）。
{ config, lib, pkgs, ... }:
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

        # Plymouth's shutdown splash.  Deliberately *not* in boot.d
        # (`enable = false`): greetd depends-on it (see the greetd service),
        # so dinit starts it right before greetd and — crucially — stops it
        # right after greetd during shutdown.  If it were in boot.d it would
        # be started first at boot and therefore stopped *last*, leaving the
        # console to itself for the whole rollback; that is what made text
        # flash on screen during shutdown.
        #
        # The stop-command runs at the beginning of the rollback.  A graceful
        # stop is not enough: wlroots restores the VT to KD_TEXT when it exits
        # cleanly, and fbcon then repaints the console buffer (greeter/session
        # logs that were written while the VT was in graphics mode).  So
        # instead SIGKILL whoever holds a DRM card: the VT stays in graphics
        # mode, the last frame freezes on screen, and plymouthd is started on
        # top of it.
        plymouth-shutdown = {
          enable = false;
          type = "scripted";
          command = pkgs.writeShellScript "plymouth-shutdown-start" "exit 0";
          stop-command = pkgs.writeShellScript "plymouth-shutdown-stop" ''
            _log=/persistent/shutdown-splash.log
            _now() { ${pkgs.coreutils}/bin/date +%s.%N; }
            _logline() { echo "$* $(_now)" >> "$_log" 2>/dev/null || true; }

            _logline "stop-command start"
            ${pkgs.coreutils}/bin/mkdir -p /run/plymouth

            # 1. 静默内核 console。cmdline 是 loglevel=3，内核仍可能输出
            #    crit/alert/emerg；任何 console 写都会触发 fbcon 的 deferred
            #    takeover，把文本画到 splash 上。
            ${pkgs.util-linux}/bin/dmesg -n 1 2>/dev/null || true

            # 2. 先启动 VT guard（见 let 里的 vtGuard）：它把 VT 钉在
            #    KD_GRAPHICS 并忽略 SIGTERM，挡住 helper 最后 kill(-1) 时
            #    plymouthd 退出导致的文字重绘。放后台、setsid 脱离本服务的
            #    进程组。
            ${pkgs.util-linux}/bin/setsid ${vtGuard}/bin/dinit-vt-guard >/dev/null 2>&1 &

            # 3. 立刻收回显示。greetd 已经停了，但 greeter 合成器（登录后是
            #    用户会话的合成器）在独立 session 里，仍持有 DRM master。
            #    这里用 SIGKILL 而不是 loginctl terminate-seat：后者同步等
            #    每个进程退出（实测约 5 秒，正好是关机时文字停留的时间），
            #    而 wlroots 收到 SIGTERM 后会优雅退出并把 VT 从 KD_GRAPHICS
            #    切回 KD_TEXT，fbcon 随即把控制台缓冲里的日志重绘出来。
            for _c in /dev/dri/card*; do
              [ -e "$_c" ] || continue
              ${pkgs.psmisc}/bin/fuser -k -9 "$_c" >/dev/null 2>&1 || true
            done

            # 4. 等 DRM 释放（SIGKILL 后通常 <50ms；上限 3 秒）。
            _i=0
            while [ "$_i" -lt 60 ]; do
              _busy=
              for _c in /dev/dri/card*; do
                [ -e "$_c" ] || continue
                if ${pkgs.psmisc}/bin/fuser -s "$_c" 2>/dev/null; then
                  _busy=$_c
                  break
                fi
              done
              [ -z "$_busy" ] && break
              ${pkgs.coreutils}/bin/sleep 0.05
              _i=$((_i + 1))
            done
            _logline "drm wait done ($_i)"

            # 5. 清空 VT 文本缓冲：如果 seatd 已经把 VT 切回 KD_TEXT，下一次
            #    console 写只会画出空屏，而不是旧的启动/会话日志。
            printf '\033c' > /dev/tty1 2>/dev/null || true
            printf '\033c' > /dev/tty0 2>/dev/null || true

            # 6. 启动 shutdown splash。设备刚释放时 plymouthd 偶尔抢不到
            #    DRM master，所以最多重试三次。
            _start_splash() {
              if [ -e /run/plymouth/pid ] && ${pkgs.procps}/bin/kill -0 "$(${pkgs.coreutils}/bin/cat /run/plymouth/pid)" 2>/dev/null; then
                ${plymouth.package}/bin/plymouth --show-splash >/dev/null 2>&1 || true
                return 0
              fi
              ${plymouth.package}/bin/plymouthd --mode=shutdown --pid-file=/run/plymouth/pid || return 1
              ${plymouth.package}/bin/plymouth --show-splash >/dev/null 2>&1 || true
              [ -e /run/plymouth/pid ] && ${pkgs.procps}/bin/kill -0 "$(${pkgs.coreutils}/bin/cat /run/plymouth/pid)" 2>/dev/null
            }
            _try=1
            while [ "$_try" -le 3 ]; do
              if _start_splash; then
                _logline "splash up (try $_try)"
                break
              fi
              _logline "plymouthd attempt $_try failed"
              ${pkgs.coreutils}/bin/sleep 0.2
              _try=$((_try + 1))
            done

            # 7. splash 已经在屏幕上了，再让 elogind 收掉 session（SIGTERM，
            #    应用有机会保存）。放后台，不阻塞 rollback；剩下的进程
            #    dinit 的 shutdown helper 会再用 SIGTERM/SIGKILL 清理。
            ${pkgs.elogind}/bin/loginctl terminate-seat seat0 >/dev/null 2>&1 &

            exit 0
          '';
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
        plymouth-quit = {
          enable = !greetd.enable;
          type = "scripted";
          command = pkgs.writeShellScript "plymouth-quit" ''
            # ask plymouthd to exit gracefully, but don't block boot for
            # seconds waiting on splash teardown; greetd needs the DRM device.
            ${pkgs.coreutils}/bin/timeout 1 ${plymouth.package}/bin/plymouth quit${lib.optionalString greetd.enable " --retain-splash"} 2>/dev/null || true
            i=0
            while [ "$i" -lt 10 ] && ${pkgs.procps}/bin/pgrep -x plymouthd >/dev/null 2>&1; do
              i=$((i + 1))
              ${pkgs.coreutils}/bin/sleep 0.05
            done
            ${pkgs.procps}/bin/pkill -9 -x plymouthd 2>/dev/null || true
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
    ];
  };
}
