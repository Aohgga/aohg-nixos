# 本地模块：用户、home 部署、XDG 目录、桌面。
{ ... }:
{
  imports = [
    ./user.nix
    ./home.nix
    ./xdg.nix
    ./desktop
  ];
}
