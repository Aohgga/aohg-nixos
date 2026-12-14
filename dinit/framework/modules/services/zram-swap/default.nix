{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.zram-swap;
in
{
  options.services.zram-swap = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable swap on a compressed zram block device.
      '';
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

    algorithm = lib.mkOption {
      type = lib.types.str;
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
  };

  config = lib.mkIf cfg.enable {
    boot.kernelModules = [ "zram" ];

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
        modprobe zram || true
        mem_kb=$(awk '/MemTotal/ {print $2}' /proc/meminfo)
        size=$((mem_kb * ${toString cfg.memoryPercent} / 100 * 1024))
        # 不用 zramctl --find：util-linux 2.42 已弃用该选项，改用 sysfs
        # （与旧 NixOS 的 zramSwap 实现一致；zram 模块由 boot.kernelModules 加载）。
        echo ${cfg.algorithm} > /sys/block/zram0/comp_algorithm 2>/dev/null || true
        echo "$size" > /sys/block/zram0/disksize
        mkswap /dev/zram0 >/dev/null
        swapon -p ${toString cfg.priority} /dev/zram0
      '';
    };
  };
}
