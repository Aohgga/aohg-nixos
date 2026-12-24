# 每周检查根 .tack 的 pin 漂移并发桌面通知；由 cron 调度。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  check = pkgs.writeShellApplication {
    name = "nixos-update-check";
    runtimeInputs = with pkgs; [
      coreutils
      git
      gnugrep
      libnotify
      tack
    ];
    text = ''
      # cron 拉起时没有图形会话环境，手动补上（通知要走会话总线）。
      XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
      export XDG_RUNTIME_DIR
      export DBUS_SESSION_BUS_ADDRESS="''${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
      export WAYLAND_DISPLAY="''${WAYLAND_DISPLAY:-wayland-0}"
      ${lib.optionalString (config.networking.proxy.default != null) ''
        export http_proxy=${lib.escapeShellArg config.networking.proxy.default}
        export https_proxy=${lib.escapeShellArg config.networking.proxy.default}
      ''}

      cd "''${REPO:-''${NRS_REPO:-$HOME/.config/aohg-nixos}}" || exit 0

      if ! out=$(tack look 2>&1); then
        notify-send -u critical "NixOS 更新检查失败" "$out" || true
        exit 0
      fi

      # tack look 的未变化行是 "unchanged"，只匹配真正漂移的 pin。
      drift=$(printf '%s\n' "$out" | grep -E '\(ahead\)|\(behind\)|: changed' || true)
      if [ -n "$drift" ]; then
        printf 'update available:\n%s\n' "$drift"
        notify-send "NixOS 有更新" "$drift" || true
      fi
    '';
  };
in
{
  config =
    {
      services.cron.systemCronJobs = lib.mkAfter [
        "0 9 * * 1 ${config.users.users.aohg.name} ${check}/bin/nixos-update-check"
      ];
    };
}
