# 用户模块。
{ inputs, pkgs, ... }:
{
  packages = [ inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default ];
}
