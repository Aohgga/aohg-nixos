# Mech 应用：jellyfin-mpv-shim（包与 aohg.home 配置放在同一处）。
# 它只读取自己的 mpv.conf，因此这里内联了相同的设置。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.jellyfin-mpv-shim ];

  aohg.home = {
    xdg.config.files."jellyfin-mpv-shim/mpv.conf".text = ''
      vo=gpu-next
      hwdec=vulkan
      gpu-api=vulkan
      gpu-context=waylandvk
      # 与 mpv.conf 相同：避开 umbriel 的 wp_color_manager_v1 重复 surface 问题。
      target-colorspace-hint=no
      profile=gpu-hq
      sub-auto=fuzzy
      osd-bar=no
      osd-font=Inter
      osc=no
      save-position-on-quit=yes
    '';
  };
  aohg.persistence.home.directories = [
    ".config/jellyfin-mpv-shim"
  ];
}
