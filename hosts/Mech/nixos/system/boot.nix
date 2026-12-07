# Mech：Intel CPU，仅有 NVIDIA GPU。理由与本仓库的 aohg-nixos 主机相同：
# kvm_amd 通过 install 规则屏蔽（udev 的 modalias 自动加载不
# 遵循黑名单），nvidia 系列模块则显式加载。
{ pkgs, ... }:
{
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "nvme"
    "usbhid"
    "usb_storage"
    "sd_mod"
  ];

  boot.kernelModules = [
    "kvm-intel"
    "nvidia"
    "nvidia_modeset"
    "nvidia_drm"
    "nvidia_uvm"
  ];

  programs.modprobe.blacklist = [ "kvm_amd" ];
  programs.modprobe.extraConfig = ''
    install kvm_amd ${pkgs.coreutils}/bin/true
  '';
}
