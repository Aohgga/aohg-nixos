# Mech：swayimg 包（无补丁；配色片段在共享的 config/apps/Graphics/swayimg.nix）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.swayimg ];
}
