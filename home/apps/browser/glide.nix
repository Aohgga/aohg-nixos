# 用户模块：只装包，浏览器配置交给运行时。
{ pkgs, ... }:
{
  packages = [ pkgs.glide-browser ];
}
