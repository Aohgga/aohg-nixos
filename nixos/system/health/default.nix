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
      "NetworkManager"
      "nix-daemon"
      "turnstiled"
      "agenix"
      "crond"
      "power-profiles-daemon"
      "scx-loader"
    ];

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
