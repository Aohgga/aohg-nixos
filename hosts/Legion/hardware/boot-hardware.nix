# Legion 主机：system/boot.nix
{
  config,
  pkgs,
  lib,
  ...
}:
{
  # splash 从 stage 2 启动，在 udev 初始化好真正的 KMS 设备之后
  # （见下方 dinit.initrd.plymouth 的说明）；因此 i915 必须留在
  # initrd 之外，好让 UKI 的 .splash 画面一直留在屏幕上，
  # 直到 plymouth 绘制同一幅画面。
  boot.initrd.kernelModules = [ ];

  boot.kernelModules = [
    "kvm-intel"
    "uinput"
    "bluetooth"
    # Proton/Wine 同步（原配置也会加载它）
    "ntsync"
    # mihomo TUN 模式需要 tun 驱动和 /dev/net/tun
    "tun"
  ];

  # dinit 延后加载 NVIDIA；该主机专属黑名单仍由 dinit 启动配置声明。
  aohg.hardware.modprobe.blacklist = [
    "nvidia"
    "nvidia_modeset"
    "nvidia_drm"
    "nvidia_uvm"
  ];

  # 对应原配置设置的 sysctl（游戏/桌面延迟）

  hardware.cpu.intel.updateMicrocode = true;
  # 把 NVIDIA 模块加载从 boot 关键路径挪到 greeter 启动之后。
  # 显式 modprobe 不受 blacklist 影响。
  dinit.services.nvidia-load = {
    type = "scripted";
    command = pkgs.writeShellScript "nvidia-load" ''
      ${lib.getExe' pkgs.kmod "modprobe"} -a \
        nvidia nvidia_modeset nvidia_drm nvidia_uvm || true
    '';
    depends-on = [ "greetd" ];
    restart = false;
    "log-type" = "buffer";
  };

  # 登录横幅（getty 读取 /etc/issue）

  # 从 stage 2 启动 plymouthd，而不是从 initrd 启动。脚本式 initrd
  # 没有 udev，所以 stage-1 的 plymouth 要么得跑在 simpledrm 上（当 i915
  # 接管设备时会卡死），要么跑在未初始化的 i915 设备上
  # （plymouth/libudev 会跳过没有 /run/udev/data 条目的设备，导致
  # splash 一片空白）。在 stage 2 中，dinit 的 `plymouth-start` 服务
  # 会等待 udev 初始化 i915 显卡，然后在它上面绘制；UKI 的 .splash
  # 画面覆盖这段时间，而 `plymouth-quit` 仍会在 greetd 之前
  # 用 --retain-splash 释放 DRM 设备。

  # systemd-boot 的 console-mode 默认是 keep（沿用固件模式）；共享 loader.nix
  # 的 max 保留给 Mech，Legion 用默认值。timeout 0 表示不等待直接启动。
  boot.loader.consoleMode = lib.mkForce "keep";
  boot.loader.timeout = lib.mkForce 0;

  # UKI 的 .splash 用 Legion 原生 1920x1080；共享默认是 1280x720，
  # 在这块屏上会被拉宽发糊。
  boot.loader.uki.splash = lib.mkForce (
    pkgs.runCommand "legion-uki-splash.bmp" {
      nativeBuildInputs = [ pkgs.imagemagick ];
    } ''
      convert -size 1920x1080 xc:black \
        \( ${pkgs.nixos-icons}/share/icons/hicolor/1024x1024/apps/nix-snowflake-white.png \
        -resize 220x220 \) -gravity center -composite "$out"
    ''
  );
}
