{ pkgs, steamPkg, ... }:
{
  environment.systemPackages = [
    steamPkg
    pkgs.protonplus
  ];
    aohg.persistence.home.directories = [
      ".aspnet"
      ".local/share/Steam"
      ".local/share/umu"
      ".steam"
    ];
}
