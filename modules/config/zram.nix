{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.zramSwap;
in
{
  options.zramSwap = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable swap on a compressed zram block device.
      '';
    };

    swapDevices = lib.mkOption {
      type = lib.types.int;
      default = 1;
      description = "Number of zram devices used as swap.";
    };

    memoryPercent = lib.mkOption {
      type = lib.types.ints.positive;
      default = 50;
      description = ''
        Size of the zram device as a percentage of total memory.

        Must be positive. Values above 100 are allowed because the device
        stores compressed data; actual memory usage depends on compressibility.
      '';
    };

    memoryMax = lib.mkOption {
      type = lib.types.nullOr lib.types.int;
      default = null;
      description = "Maximum size in bytes of each zram swap device; null uses memoryPercent.";
    };

    algorithm = lib.mkOption {
      type = lib.types.either (
        lib.types.enum [
          "842"
          "lzo"
          "lzo-rle"
          "lz4"
          "lz4hc"
          "zstd"
        ]
      ) lib.types.str;
      default = "zstd";
      example = "lz4";
      description = ''
        Compression algorithm passed to {command}`zramctl`.
      '';
    };

    priority = lib.mkOption {
      type = lib.types.int;
      default = 5;
      description = ''
        Swap priority of the zram device. Higher values are preferred by
        the kernel over lower-priority swap devices.
      '';
    };

    writebackDevice = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Optional writeback device for incompressible zram pages.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.writebackDevice == null || cfg.swapDevices <= 1;
        message = "A single writeback device cannot be shared among multiple zram devices.";
      }
    ];

    dinit.tasks.zram-swap = {
      description = "zram swap (${toString cfg.memoryPercent}% RAM, ${cfg.algorithm})";
      conditions = [
        "service/syslogd/ready"
        "task/modprobe/success"
      ];
      log = { };
      command = pkgs.writeShellScript "zram-swap" ''
        set -eu
        export PATH=${
          lib.makeBinPath [
            pkgs.coreutils
            pkgs.util-linux
            pkgs.gnugrep
            pkgs.gawk
            pkgs.kmod
          ]
        }
        grep -q zram /proc/swaps && exit 0
        # 任务可能在 modprobe 任务之前运行；显式加载模块（幂等）。
        modprobe zram num_devices=${toString cfg.swapDevices} || true
        mem_kb=$(awk '/MemTotal/ {print $2}' /proc/meminfo)
        size=$((mem_kb * ${toString cfg.memoryPercent} / 100 * 1024))
        ${lib.optionalString (cfg.memoryMax != null) ''
          if [ "$size" -gt ${toString cfg.memoryMax} ]; then
            size=${toString cfg.memoryMax}
          fi
        ''}
        # 不用 zramctl --find：util-linux 2.42 已弃用该选项，改用 sysfs
        # （与旧 NixOS 的 zramSwap 实现一致；zram 模块由本任务加载）。
        for i in $(seq 0 $(( ${toString cfg.swapDevices} - 1 ))); do
          echo ${cfg.algorithm} > /sys/block/zram$i/comp_algorithm 2>/dev/null || true
          ${lib.optionalString (cfg.writebackDevice != null) ''
            echo ${lib.escapeShellArg (toString cfg.writebackDevice)} > /sys/block/zram$i/backing_dev 2>/dev/null || true
          ''}
          echo "$size" > /sys/block/zram$i/disksize
          mkswap /dev/zram$i >/dev/null
          swapon -p ${toString cfg.priority} /dev/zram$i
        done
      '';
    };
  };
}
