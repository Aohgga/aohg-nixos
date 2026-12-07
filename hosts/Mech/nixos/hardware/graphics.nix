# Mech：单块 NVIDIA 显卡（开源内核模块）。Vulkan/VA-API 只能使用
# 它，否则 Mesa 的软件/llvmpipe 路径会混进来。
{
  config,
  pkgs,
  ...
}:
{
  hardware.graphics.enable = true;
  hardware.graphics.extraPackages = [ pkgs.vulkan-loader ];

  hardware.nvidia = {
    enable = true;
    package = config.boot.kernelPackages.nvidiaPackages.latest;
    kernelModule = "open";
    modesetting.enable = true;
    videoAcceleration = true;
  };

  environment.variables = {
    LIBVA_DRIVER_NAME = "nvidia";
    VK_ICD_FILENAMES = "/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json";
  };

  # reims-ctl 只扫描标准的 Vulkan ICD 目录，而 /etc 在
  # 它的列表里；NixOS 把清单放在 /run/opengl-driver 下。
  environment.etc."vulkan/icd.d/nvidia_icd.json".source =
    "${config.hardware.nvidia.package}/share/vulkan/icd.d/nvidia_icd.json";

  # TODO: services.lact（lact 守护进程）尚未加入 dinit 框架。
}
