# 用户模块：Legion 的 GTK 与 kitty 字体（点阵宋体 / Terminess）。
{ lib, ... }:
{
  xdg.config.files = {
    "gtk-3.0/settings.ini".text = lib.mkForce ''
      [Settings]
      gtk-theme-name=adw-gtk3
      gtk-icon-theme-name=Papirus
      gtk-cursor-theme-name=Bibata-Modern-Ice
      gtk-cursor-theme-size=20
      gtk-font-name=WenQuanYi WenQuanYi Bitmap Song 12
    '';

    "kitty/kitty.conf".text = lib.mkForce ''
      font_family Terminess Nerd Font
      font_size 12
      shell_integration no-rc

      background_blur 1
      background_opacity 0.6
      include themes/noctalia.conf
      initial_window_height 768
      initial_window_width 1024
      remember_window_size no
      shell fish
      window_margin_width 5
      window_padding_width 3 10 3
    '';
  };
}
