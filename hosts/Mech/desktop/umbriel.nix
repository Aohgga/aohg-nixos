# Mech 主机：umbriel 输出设置（两个显示器，165/120 Hz）。
{ config, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {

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
