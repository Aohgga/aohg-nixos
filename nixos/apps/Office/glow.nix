{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.glow
  ];
}
