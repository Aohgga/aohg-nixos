# Legion 主机入口（dinit）。
{ ... }:
{
  imports = [
    ../../modules/default.nix
    ./apps
    ./desktop
    ./hardware
    ./system
  ];

  networking.hostName = "Legion";
}
