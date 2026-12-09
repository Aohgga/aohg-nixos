# 用户模块：Mech 的 umbriel 配置（只写和共享模块不同的部分，覆盖项用 lib.mkForce）。
{ config, ... }:
let
  user = config.aohg.primaryUser.name;
in
{
  hjem.users.${user}.programs.umbriel.settings = {
    output = {
      eDP-1 = {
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
      };
      DP-1 = {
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
      };
    };
  };
}
