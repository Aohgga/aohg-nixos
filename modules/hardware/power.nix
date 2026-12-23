# 通用电源管理：共享配置只写 aohg.hardware.power。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.hardware.power;
in
{
  options.aohg.hardware.power = {
    scx = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
      defaultSched = lib.mkOption {
        type = lib.types.str;
        default = "scx_bpfland";
      };
    };
    zram = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
      memoryPercent = lib.mkOption {
        type = lib.types.ints.positive;
        default = 50;
      };
      algorithm = lib.mkOption {
        type = lib.types.str;
        default = "lz4";
      };
      priority = lib.mkOption {
        type = lib.types.int;
        default = 5;
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkMerge [
      (lib.mkIf cfg.scx.enable {
        services.scx-loader = {
          enable = true;
          defaultSched = cfg.scx.defaultSched;
        };
      })
      (lib.mkIf cfg.zram.enable {
        services.zram-swap = {
          enable = true;
          memoryPercent = cfg.zram.memoryPercent;
          algorithm = cfg.zram.algorithm;
          priority = cfg.zram.priority;
        };
      })
    ])
    {
      aohg.persistence.system.directories = [
        "/var/lib/power-profiles-daemon"
        "/var/lib/systemd/backlight"
        "/var/lib/upower"
      ];
    }
  ];
}
