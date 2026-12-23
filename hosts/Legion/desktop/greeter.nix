# Legion 的 noctalia-greeter 配置（共享）。
{ pkgs, ... }:
{
  aohg.greeter = {
    dinit-health.enable = true;
    enable = true;
    cursor = {
      theme = "miku-cursor-linux";
      size = 24;
      path = pkgs.miku-cursors;
    };
    output.refreshRate = "DP-1:59.997; eDP-1:60.164";
    gettyTtys = [ "tty2" "tty3" ];
  };
}
