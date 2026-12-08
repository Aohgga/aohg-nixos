{ pkgs, steamPkg, ... }:
{
  environment.systemPackages = [
    steamPkg
    pkgs.protonplus
  ];
}
