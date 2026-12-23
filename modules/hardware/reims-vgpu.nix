# reims-vgpu 模块：包、设备权限、USB 规则、Vulkan ICD 与 VM 目录布局都在内部处理。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.reims-vgpu;
  user = config.aohg.user.name;
  userAttrs = config.users.users.${user};
  home = userAttrs.home;
  group = userAttrs.group;
  vmDir = if lib.hasPrefix "/" cfg.vmDir then cfg.vmDir else "${home}/${cfg.vmDir}";
  dataDir = "${home}/.local/share/reims-ctl";
in
{
  options.reims-vgpu = {
    enable = lib.mkEnableOption "reims-vgpu";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.reims-vgpu;
      description = "reims-vgpu bundle (reims-ctl, QEMU, guest files).";
    };
    vmDir = lib.mkOption {
      type = lib.types.str;
      default = "VMs/reims-vgpu";
      description = "reims-ctl 的 VM 目录；相对 home 或绝对路径。";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    users.groups.kvm = { };
    aohg.user.extraGroups = [ "kvm" ];

    aohg.persistence.home.directories = [
      ".config/reims-ctl"
      ".local/share/reims-ctl"
    ];

    # reims-ctl 默认在 data-dir/vms 下创建 VM；把该目录链接到 VMs 子目录。
    # 使用 L（不加 +），已有真实 vms 目录时不会强行替换。
    aohg.tmpfiles.rules = [
      "d ${vmDir} 0755 ${user} ${group} -"
      "d ${dataDir} 0755 ${user} ${group} -"
      "L ${dataDir}/vms - - - - ${vmDir}"
    ];

    # USB devices other than hubs go to kvm and to the active seat user, so a
    # VM started over SSH or in a desktop session can open them.
    services.udev.packages = [
      (pkgs.writeTextDir "etc/udev/rules.d/70-reims-ctl-usb.rules" ''
        SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{bDeviceClass}!="09", GROUP="kvm", MODE="0664", TAG+="uaccess"
      '')
    ];

    # reims-ctl scans the standard /etc Vulkan ICD directory.
    environment.etc."vulkan/icd.d/nvidia_icd.json".source =
      "${config.hardware.nvidia.package}/share/vulkan/icd.d/nvidia_icd.json";
    environment.etc."vulkan/icd.d/intel_icd.x86_64.json".source =
      "${pkgs.mesa}/share/vulkan/icd.d/intel_icd.x86_64.json";
  };
}
