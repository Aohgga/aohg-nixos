# Mech 的 noctalia-greeter 配置（共享）。
{ pkgs, ... }:
{
  services.displayManager.noctalia-greeter = {
    enable = true;
    cursorTheme = {
      name = "Bibata-Modern-Ice";
      package = pkgs.bibata-cursors;
    };
    settings = {
      cursor.size = 20;
      output.refresh_rate = "DP-1:119.880; eDP-1:165.003";
    };
  };
  services.getty.ttys = [ "tty2" "tty3" "tty4" "tty5" "tty6" ];
}
