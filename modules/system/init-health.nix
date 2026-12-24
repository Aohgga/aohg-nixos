# dinit-health 的中心基础检查；应用模块通过各自的 dinit-health.enable 选项追加检查。
{
  config,
  lib,
  ...
}:
{
  config = {
    services.dinit-health = {
      services = [
        "dbusd"
        "elogind"
        "polkitd"
        "sshd"
        "NetworkManager"
        "nix-daemon"
        "turnstiled"
        "crond"
      ]
      ++ lib.optionals ((config.services ? tuned) && config.services.tuned.enable) [
        "tuned"
        "tuned-ppd"
      ]
      ++ lib.optionals (!((config.services ? tuned) && config.services.tuned.enable)) [
        "power-profiles-daemon"
      ]
      ++ [
        "scx-loader"
        "syslogd"
        "bluetoothd"
      ]
      ++ lib.optionals ((config.services ? smartd) && config.services.smartd.enable) [
        "smartd"
      ]
      ++ [
        "udisks2"
        "chronyd"
        "nftables"
        "upowerd"
        "wpa_supplicant"
        "accounts-daemon"
        "mihomo"
      ];

      fontconfigCheck = {
        match = "WenQuanYi WenQuanYi Bitmap Song";
        expect = "wenquanyi";
      };
    };
  };
}
