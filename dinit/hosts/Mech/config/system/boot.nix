# Mech：Intel CPU + NVIDIA dGPU（可关闭）+ Intel 核显。kvm_amd 通过
# install 规则屏蔽（udev 的 modalias 自动加载不遵循黑名单）；nvidia
# 系列模块和 i915 都显式加载，dGPU 关闭时由 i915 驱动核显。
{ config, pkgs, lib, ... }:
{
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "nvme"
    "usbhid"
    "usb_storage"
    "sd_mod"
  ];

  # 与 systemd 版一致：nvidia 系列在 boot 早期显式加载，保证游戏/合成器
  # 启动前 NVIDIA 驱动（DRM、uvm、nvlink）已完全初始化。交给 udev 按需
  # 加载时，游戏 Vulkan 的设备枚举会卡在未就绪的 NVIDIA 上。
  boot.kernelModules = [
    "kvm-intel"
    "i915"
    "nvidia"
    "nvidia_modeset"
    "nvidia_drm"
    "nvidia_uvm"
    "ntsync"
  ];

  # Mech 是混合模式：nvidia 设备也在，stage 2 里它可能先注册成 card0，
  # plymouth 默认选 card0 就画到了没有连接显示器的 dGPU 上（屏幕上看
  # 不到 splash，只剩 i915 上的文字）。让 i915 在 initrd 里先注册成
  # card0，plymouth 就会选它。
  boot.initrd.kernelModules = [ "i915" ];

  # i915 进 initrd 后 UKI .splash 会短暂被接管，所以 plymouth 也从
  # initrd 启动（KMS 设备），整段启动保持同一画面；stage 2 的
  # plymouth-start 检测到 daemon 已在运行，直接 show-splash。
  dinit.initrd.plymouth = lib.mkForce true;

  # UKI 的 .splash 用 eDP 原生分辨率（2560x1440），雪花 220px 居中；
  # 共享 loader 的默认图是 1280x720，在这块屏上只占中间一小块。
  boot.loader.uki.splash = lib.mkForce (
    pkgs.runCommand "mech-uki-splash.bmp" {
      nativeBuildInputs = [ pkgs.imagemagick ];
    } ''
      convert -size 2560x1440 xc:black \
        \( ${pkgs.nixos-icons}/share/icons/hicolor/1024x1024/apps/nix-snowflake-white.png \
        -resize 220x220 \) -gravity center -composite "$out"
    ''
  );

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
  # Linux 内核：跟踪最新上游版本（与旧共享模块一致）。
  boot.kernelPackages = pkgs.linuxPackages_latest;


  boot.kernel.sysctl = {
    "kernel.split_lock_mitigate" = 0;
    "vm.max_map_count" = 2147483642;
    "vm.swappiness" = 100;
  };

  # dinit 没有 systemd 的 DefaultLimitNOFILE；pam_limits 只读
  # /etc/security/limits.conf 和 limits.d。不设的话登录会话只有 4096，
  # Proton 的 wineserver 会在启动阶段崩（游戏闪退在 logo）。
  environment.etc."security/limits.d/99-pbz-nofile.conf".text = ''
    *        soft    nofile    524288
    *        hard    nofile    524288
  '';

  # dinit 自身从内核继承的 hard nofile 只有 4096，pam_limits 会被这个
  # hard 上限卡住提不上去。turnstiled 是用户会话的父进程，在这里把
  # rlimit 提上去，dinit --user 和 Steam 会继承。
  dinit.services.turnstiled = {
    "rlimit-nofile" = 524288;
  };
  dinit.services.greetd = lib.mkIf config.services.greetd.enable {
    "rlimit-nofile" = 524288;
  };
}
