# 共享应用：app2unit（把命令行程序打包成 .desktop 单元）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.app2unit ];
}
