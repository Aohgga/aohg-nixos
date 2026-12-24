# Legion 的 noctalia-greeter 配置（共享）。
{ pkgs, ... }:
{
  services.displayManager.noctalia-greeter = {
    enable = true;
    cursorTheme = {
      name = "miku-cursor-linux";
      package = pkgs.miku-cursors;
    };
    settings = {
      cursor.size = 24;
      output.refresh_rate = "DP-1:59.997; eDP-1:60.164";
    };
  };
  services.getty.ttys = [ "tty2" "tty3" ];
}
