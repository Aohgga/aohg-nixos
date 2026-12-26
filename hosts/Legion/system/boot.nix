# Legion 的内核/固件共享启动配置。
{ pkgs, ... }:
{
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "nvme"
    "usb_storage"
    "sd_mod"
    "xfs"
    "vfat"
  ];

  # GTX 1050 Ti 需要 NVIDIA legacy_580；该驱动的 DRM 代码尚不兼容
  # Linux 7.4 的 API，固定到 7.3 LTS。
  boot.kernelPackages = pkgs.linuxPackages_7_3;
  boot.kernel.sysctl = {
    "kernel.split_lock_mitigate" = 0;
    "vm.max_map_count" = 2147483642;
    "vm.swappiness" = 100;
  };

  hardware.firmware = [
    pkgs.linux-firmware
    pkgs.wireless-regdb
  ];
  hardware.cpu.intel.updateMicrocode = true;

  boot.blacklistedKernelModules = [
    "ideapad_laptop"
    "kvm_amd"
    "nouveau"
  ];
  boot.extraModprobeConfig = ''
    install ideapad_laptop ${pkgs.coreutils}/bin/true
    install kvm_amd ${pkgs.coreutils}/bin/true
  '';
}
