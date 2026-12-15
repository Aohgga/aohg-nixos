# Mech 主机：umbriel 输出设置（两个显示器，165/120 Hz）。
{ ... }:
{
  programs.umbriel.settings = {

      # 混合模式下 i915 是自动发现的主 GPU；按官方 [drm] 配置忽略 Intel，
      # 让 umbriel 只使用 NVIDIA 显卡。
      drm.ignored_pci_addresses = [ "0000:00:02.0" ];

      output = {
        "eDP-1" = {
          enabled = true;
          mode = "2560x1440@165.003";
          position = [ 0 0 ];
          scale = 1.6;
          transform = "normal";
          vrr = "always";
          tearing = true;
          direct_scanout = true;
          workspaces = "dynamic";
          min_workspaces = 1;
          workspace_axis = "vertical";
          layout.mode = "scrolling";
        };
        "DP-1" = {
          enabled = true;
          focus_at_startup = true;
          mode = "3840x2160@119.88";
          position = [ 1600 0 ];
          scale = 1.6;
          transform = "normal";
          tearing = true;
          direct_scanout = true;
          bit_depth = 10;
          workspaces = "dynamic";
          min_workspaces = 1;
          workspace_axis = "vertical";
          layout.mode = "stacking";
        };
      };
    };
}
