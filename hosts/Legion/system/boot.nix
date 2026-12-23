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

  boot.kernelPackages = pkgs.linuxPackages_latest;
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

  aohg.hardware.modprobe = {
    blacklist = [
      "ideapad_laptop"
      "kvm_amd"
      "nouveau"
    ];
    extraConfig = ''
      install ideapad_laptop ${pkgs.coreutils}/bin/true
      install kvm_amd ${pkgs.coreutils}/bin/true
    '';
  };
}
