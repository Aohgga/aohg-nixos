# TB321FU 平板 host（dinit）。
{ ... }:
{
  imports = [
    ../../modules/default.nix
    ./apps
    ./desktop
    ./hardware
    ./system
  ];

  networking.hostName = "tb321fu";
}
