# Mech：reims-vgpu 支持（通过 kvm 组访问 /dev/udmabuf；指向 /etc 的
# Vulkan ICD 符号链接在 hardware/graphics.nix 中）。
{ config, ... }:
{
  users.groups.kvm = { };

  users.users.aohg.extraGroups = [ "kvm" ];

  # reims-ctl 只扫描标准的 Vulkan ICD 目录。
  environment.etc."vulkan/icd.d/nvidia_icd.json".source =
    "${config.hardware.nvidia.package}/share/vulkan/icd.d/nvidia_icd.json";
}
