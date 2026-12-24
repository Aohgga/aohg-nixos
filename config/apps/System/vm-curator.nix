# 用户模块：vm-curator（包 + 设置）。
{ config, pkgs, ... }:
let
  home = config.users.users.${config.users.users.aohg.name}.home;
in
{
  environment.systemPackages = [
    pkgs.vm-curator
    pkgs.qemu_kvm
  ];

  aohg.home.xdg.config.files."vm-curator/config.toml".text = ''
    vm_library_path = "${home}/VMs/vm-curator"
    metadata_path = "${home}/.config/vm-curator/metadata"
    ascii_art_path = "${home}/.config/vm-curator/ascii"
    snapshot_prefix = "snapshot"
    default_memory_mb = 8192
    default_cpu_cores = 8
    default_disk_size_gb = 64
    default_display = "sdl"
    default_enable_kvm = true
    confirm_before_launch = true
    enable_multi_gpu_passthrough = false
    default_ivshmem_size_mb = 64
    show_gpu_warnings = true
    single_gpu_enabled = false
    single_gpu_auto_tty = false
    looking_glass_auto_launch = true
  '';

  aohg.persistence.home.directories = [
    ".config/vm-curator"
    "VMs"
  ];
}
