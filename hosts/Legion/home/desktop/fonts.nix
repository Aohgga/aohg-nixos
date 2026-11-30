# 用户模块：Legion 的额外字体包。字体本身的选择在 nixos/hosts/Legion/fonts.nix
# 里用 local.fonts.* 覆盖。
{ pkgs, ... }:
{
  packages = [ pkgs.miku-cursors ];
}
