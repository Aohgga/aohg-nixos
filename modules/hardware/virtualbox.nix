# 通用 VirtualBox 宿主机开关。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.hardware.virtualbox;
in
{
  options.aohg.hardware.virtualbox = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    enableExtensionPack = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    dinit-health.enable = lib.mkEnableOption "dinit health check for VirtualBox";
  };

  config =
    lib.mkIf cfg.enable {
      programs.virtualbox = {
        enable = true;
        enableExtensionPack = cfg.enableExtensionPack;
      };
      services.dinit-health.services = lib.mkIf (
        cfg.dinit-health.enable && config.dinit.services ? vboxnet0
      ) [ "vboxnet0" ];
    };
}
