# 共享 umbriel 配置（hjem 模块）：overview
{ ... }:
{
  programs.umbriel.settings = {
    overview = {
      background_blur = false;
      scroll_factor_horizontal = 1.0;
      scroll_factor_vertical = 1.0;
      shortcut_keys = "1234567890";
      shortcuts = true;
      workspace_wallpaper = false;
      zoom = 0.5;
    };
  };
}
