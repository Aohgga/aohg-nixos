# 共享 umbriel 配置（aohg.home 模块）：overview
{ config, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    overview = {
      zoom = 0.5;
      scroll_factor_horizontal = 1.0;
      scroll_factor_vertical = 1.0;
      background_blur = true;
      workspace_wallpaper = true;
      shortcuts = true;
      titles = true;
      close_buttons = true;
      shortcut_keys = "1234567890";
      right_button_pan = false;
    };
  };
}
