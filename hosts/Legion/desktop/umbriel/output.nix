# Legion：umbriel 覆盖——output。
{ config, lib, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    output = {
      eDP-1 = {
        enabled = true;
        focus_at_startup = true;
        mode = "1920x1080@60.164";
        position = [ 0 0 ];
        scale = 1.0;
        transform = "normal";
        workspaces = "dynamic";
        min_workspaces = 1;
        workspace_axis = "vertical";
      };
      DP-1 = {
        enabled = true;
        mode = "3840x2160@59.997";
        position = [ 1920 0 ];
        scale = 1.6;
        transform = "normal";
        tearing = true;
        direct_scanout = true;
        bit_depth = 10;
        workspaces = "dynamic";
        min_workspaces = 1;
        workspace_axis = "vertical";
      };
    };
  };
}
