# 共享 umbriel 配置（hjem 模块）：overview
{ config, ... }:
let
  user = config.aohg.primaryUser.name;
in
{
  hjem.users.${user}.programs.umbriel.settings = {
    overview = {
      zoom = 0.5;
      scroll_factor_horizontal = 1.0;
      scroll_factor_vertical = 1.0;
      background_blur = false;
      workspace_wallpaper = false;
      shortcuts = true;
      shortcut_keys = "1234567890";
    };
  };
}
