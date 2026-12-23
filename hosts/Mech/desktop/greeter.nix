# Mech 的 noctalia-greeter 配置（共享）。
{ pkgs, ... }:
{
  aohg.greeter = {
    dinit-health.enable = true;
    enable = true;
    cursor = {
      theme = "Bibata-Modern-Ice";
      size = 20;
      path = pkgs.bibata-cursors;
    };
    output.refreshRate = "DP-1:119.880; eDP-1:165.003";
    gettyTtys = [ "tty2" "tty3" "tty4" "tty5" "tty6" ];
  };
}
