# 用户模块。
{ inputs, pkgs, ... }:
{
  packages = [ inputs.helium-flake.packages.${pkgs.stdenv.hostPlatform.system}.default ];
}
