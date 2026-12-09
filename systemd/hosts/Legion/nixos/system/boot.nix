{ modulesPath, pkgs, ... }:
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "nvme"
    "usb_storage"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.extraModulePackages = [ ];

  # 用 NVIDIA 闭源驱动，屏蔽 nouveau；Legion 的 ideapad_laptop 会和电源管理冲突。
  boot.blacklistedKernelModules = [
    "ideapad_laptop"
    "kvm_amd"
    "nouveau"
  ];
  # udev 的 modalias 自动加载不读 modprobe blacklist，用 install 规则拦掉。
  boot.extraModprobeConfig = ''
    install ideapad_laptop ${pkgs.coreutils}/bin/true
    install kvm_amd ${pkgs.coreutils}/bin/true
  '';
  boot.kernelModules = [
    "kvm-intel"
    "nvidia"
    "nvidia_modeset"
    "nvidia_drm"
    "nvidia_uvm"
  ];
}
