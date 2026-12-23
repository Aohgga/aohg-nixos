# 通用 lact 守护进程开关。
{
  config,
  lib,
  ...
}:
{
  options.aohg.hardware.lact.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
  };
  options.aohg.hardware.lact.dinit-health.enable = lib.mkEnableOption "dinit health check for lact";

  config = lib.mkMerge [
    (lib.mkIf config.aohg.hardware.lact.enable {
      services.lact.enable = true;
      services.dinit-health.services = lib.mkIf config.aohg.hardware.lact.dinit-health.enable [ "lactd" ];
    })
    (lib.mkIf config.aohg.hardware.lact.enable {
      aohg.persistence.home.directories = [ ".config/lact" ];
      aohg.persistence.system.directories = [ "/etc/lact" ];
    })
  ];
}
