{ config, pkgs, ... }:
let
  user = config.aohg.primaryUser.name;
in
{
  aohg.packages = [ pkgs.jellyfin-mpv-shim ];

  aohg.persistence.home.directories = [
    ".config/jellyfin-mpv-shim"
  ];

  # jellyfin-mpv-shim 只读自己的 mpv.conf，没有系统级目录，所以内联同一份设置。
  hjem.users.${user}.xdg.config.files."jellyfin-mpv-shim/mpv.conf".text = ''
    vo=gpu-next
    hwdec=vulkan
    gpu-api=vulkan
    gpu-context=waylandvk
    profile=gpu-hq
    sub-auto=fuzzy
    osd-bar=no
    osd-font=Inter
    osc=no
    save-position-on-quit=yes
  '';
}
