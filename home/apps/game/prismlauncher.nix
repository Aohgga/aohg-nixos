# 用户模块。
{ pkgs, ... }:
{
  packages = [
    (pkgs.prismlauncher.override {
      jdks = [ pkgs.jdk25 ];
    })
  ];
}
