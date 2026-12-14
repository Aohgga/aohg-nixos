# Mech：NVIDIA dGPU（开源内核模块）+ Intel 核显。与 systemd 版一致，
# 运行时 Vulkan/VA-API 走 NVIDIA（games 用 dGPU）；Intel 的包和 ICD
# 链接保留，需要时把环境变量指回 iHD / intel_icd 即可。
{
  config,
  pkgs,
  ...
}:
{
  hardware.graphics.enable = true;
  hardware.graphics.extraPackages = [
    pkgs.vulkan-loader
    # Intel 核显的 VA-API 驱动（iHD）。
    pkgs.intel-media-driver
  ];

  hardware.nvidia = {
    enable = true;
    package = config.boot.kernelPackages.nvidiaPackages.latest;
    kernelModule = "open";
    modesetting.enable = true;
    videoAcceleration = true;
  };

  environment.variables = {
    # 与 systemd 版一致：Vulkan/VA-API 走 NVIDIA（games 在 dGPU 上跑）。
    LIBVA_DRIVER_NAME = "nvidia";
    VK_ICD_FILENAMES = "/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json";
    # 注意：environment.variables 会经 pam_env 进入 greeter/umbriel，
    # WLR_DRM_DEVICES 这类合成器变量不要放这里（noctalia-greeter 会因
    # 无法打开该路径而启动失败）。
  };

  # reims-ctl 只扫描标准的 Vulkan ICD 目录，而 /etc 在
  # 它的列表里；NixOS 把清单放在 /run/opengl-driver 下。
  environment.etc."vulkan/icd.d/nvidia_icd.json".source =
    "${config.hardware.nvidia.package}/share/vulkan/icd.d/nvidia_icd.json";

  # Intel 的 Mesa ICD（与 NVIDIA 的并存，reims-ctl 等只扫 /etc 的工具
  # 在 dGPU 关闭时也能找到 Intel）。
  environment.etc."vulkan/icd.d/intel_icd.x86_64.json".source =
    "${pkgs.mesa}/share/vulkan/icd.d/intel_icd.x86_64.json";

}
