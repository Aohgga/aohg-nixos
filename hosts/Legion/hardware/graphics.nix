# Legion 主机：显卡（Intel UHD 630 核显 + NVIDIA GTX 1050 Ti 双显卡）。
{
  config,
  pkgs,
  ...
}:
{
  # 对应真实 Legion 配置中的 hardware/graphics.nix

  hardware.graphics.enable = true;

  hardware.graphics.extraPackages = [
    pkgs.intel-media-driver
    pkgs.vulkan-loader
  ];

  # Intel Gen9.5（i5-8300H）的硬件解码走 iHD（与 Mech 的 NVIDIA 不同，
  # 所以这个变量放在 host 层，不再放共享 theme 模块）。
  environment.variables.LIBVA_DRIVER_NAME = "iHD";

  hardware.nvidia = {
    enable = true;
    package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
    kernelModule = "closed";
    modesetting.enable = true;
    # NVIDIA 驱动探测约 4.4s，是当前 boot 的最长关键路径。Legion 的内屏
    # 用 i915，greeter 不需要 nvidia；延后到 greetd 之后再加载，缩短启动。
    bootKernelModules = false;
  };

  # 保留 NVIDIA 驱动的 .run 源文件：boot.kernelPackages 用的是
  # linuxPackages_latest，每次内核升级都会用同一份 .run 重新编译 nvidia
  # 内核模块。这个源文件不在运行时闭包里，若不显式引用，nix-collect-garbage
  # 会把它删掉，下一次 switch 又得从 NVIDIA 重新下载约 380 MB。
  # 放在 /etc 下的软链接本身不常用，只作为 GC root 让源文件留在系统闭包中。
  environment.etc."nvidia-driver/NVIDIA-Linux-x86_64-${config.hardware.nvidia.package.version}.run".source =
    config.hardware.nvidia.package.src;
}
