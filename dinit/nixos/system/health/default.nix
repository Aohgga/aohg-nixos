# 健康检查的配置（框架模块 services.dinit-health）。
{ config, lib, ... }:
{
  services.dinit-health = {
    enable = true;

    services = [
      "dbusd"
      "elogind"
      "polkitd"
      "greetd"
      "sshd"
      "NetworkManager"
      "nix-daemon"
      "turnstiled"
      "agenix"
      "crond"
      "power-profiles-daemon"
      "scx-loader"
      "syslogd"
      "bluetoothd"
      "smartd"
      "udisks2"
      "chronyd"
      "nftables"
      "upowerd"
      "wpa_supplicant"
      "accounts-daemon"
      "mihomo"
    ]
    ++ lib.optionals (config.dinit.services ? lactd) [ "lactd" ]
    ++ lib.optionals (config.dinit.services ? vboxnet0) [ "vboxnet0" ]
    ++ lib.optionals (config.dinit.services ? jellyfin) [ "jellyfin" ]
    ++ lib.optionals (config.dinit.services ? ydotoold) [ "ydotoold" ];

    fontconfigCheck = {
      match = "WenQuanYi WenQuanYi Bitmap Song";
      expect = "wenquanyi";
    };

    fcitxCheck = true;
    portalCheck = true;
    greeterLog = "/tmp/noctalia-greeter.log";

    userServices = lib.optional (config.dinit.userServices ? mouselook) "mouselook";
  };
}
