# 通用音频（PipeWire）配置：共享配置只写 aohg.hardware.audio。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.aohg.hardware.audio;
in
{
  options.aohg.hardware.audio = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    alsa = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
      support32Bit = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
    };
    pulse.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
    };
  };

  config =
    lib.mkIf cfg.enable {
      programs.pipewire = {
        enable = true;
        alsa.enable = cfg.alsa.enable;
        alsa.support32Bit = cfg.alsa.support32Bit;
        settings = cfg.settings;
      };
      environment.systemPackages = [ pkgs.wireplumber ];
    };
}
