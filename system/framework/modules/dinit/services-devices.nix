# mdevd/udev 设备管理与 DRM 就绪服务（从 services.nix 拆出）。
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
    ];
  };
}
