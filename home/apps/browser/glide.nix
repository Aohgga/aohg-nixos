# 用户模块：glide 的 home-manager 模块不再使用，只装包，浏览器配置交给运行时。
{ inputs, pkgs, ... }:
{
  packages = [ inputs.glide.packages.${pkgs.stdenv.hostPlatform.system}.default ];
}
