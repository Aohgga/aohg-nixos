{ pkgs, ... }:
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
      cd "$HOME/.config/aohg-nixos/systemd" || exit 0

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
  systemd.user.services.nixos-update-check = {
    description = "Check NixOS config updates";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${check}/bin/nixos-update-check";
      Environment = [
        "http_proxy=http://127.0.0.1:7890"
        "https_proxy=http://127.0.0.1:7890"
      ];
    };
  };

  systemd.user.timers.nixos-update-check = {
    description = "Weekly NixOS update check";
    timerConfig = {
      OnCalendar = "Mon 09:00";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
    wantedBy = [ "timers.target" ];
  };
}
