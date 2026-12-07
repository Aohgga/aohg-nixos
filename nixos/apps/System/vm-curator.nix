{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.vm-curator
  ];
}
