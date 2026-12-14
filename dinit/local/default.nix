# 本地模块：用户、home 部署、XDG 目录、桌面、自定义服务。
{ ... }:
{
  imports = [
    ./user.nix
    ./home.nix
    ./xdg.nix
    ./desktop
    ./services
  ];
}
