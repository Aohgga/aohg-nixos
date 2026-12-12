{ lib, pkgs, ... }:
{
  boot = {
    loader = {
      systemd-boot = {
        enable = true;
        configurationLimit = 5;
      };
      efi.canTouchEfiVariables = true;
      timeout = 0;
    };
    kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
    kernelParams = [
      "quiet"
      "rd.systemd.show_status=auto"
      "rd.udev.log_level=3"
    ];
    kernelModules = [ "ntsync" ];
    kernel.sysctl = {
      "kernel.split_lock_mitigate" = 0;
      "vm.max_map_count" = 2147483642;
      "vm.swappiness" = 100;
    };
    consoleLogLevel = 3;
    plymouth.enable = true;
    zswap.enable = false;
  };

  # UKI 由 boot.uki 模块生成（`config.system.build.uki`）。NixOS 上游还没有把
  # UKI 接入 systemd-boot 的安装流程（UKI 的 cmdline 引用 toplevel，而
  # bootloader 安装属于 toplevel，写进配置会无限递归），所以用
  # `scripts/install-uki.sh` 把生成的 UKI 复制到 ESP 的 /EFI/Linux/，
  # systemd-boot 会自动发现。classic 启动项保留，作为回退。
  zramSwap = {
    enable = true;
    algorithm = "lz4";
    memoryPercent = 50;
  };
}
