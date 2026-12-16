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
}
