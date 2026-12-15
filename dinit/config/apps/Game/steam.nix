{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.steam
    pkgs.protonplus
  ];
  aohg.persistence.home.directories = [
    ".aspnet"
    ".local/share/Steam"
    ".local/share/umu"
    ".steam"
  ];
}
