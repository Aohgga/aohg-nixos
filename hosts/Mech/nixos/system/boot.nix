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

  # dinit 框架的 hardware.firmware 默认是空列表（NixOS 靠 not-detected.nix
  # 自动启用 enableRedistributableFirmware，框架没有这段）。缺了这两样，
  # iwlwifi/btusb 拿不到固件，无线网卡根本不出现，NM 自然扫描不到网络；
  # wireless-regdb 提供 cfg80211 启动时加载的 regulatory.db。
  hardware.firmware = [
    pkgs.linux-firmware
    pkgs.wireless-regdb
  ];

  programs.modprobe.blacklist = [ "kvm_amd" ];
  programs.modprobe.extraConfig = ''
    install kvm_amd ${pkgs.coreutils}/bin/true
  '';
}
