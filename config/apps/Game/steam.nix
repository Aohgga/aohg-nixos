{ pkgs, ... }:
{
  programs.steam.enable = true;
  environment.systemPackages = [
    pkgs.protonplus
  ];
  aohg.persistence.home.directories = [
    ".aspnet"
    ".local/share/Steam"
    ".local/share/umu"
    ".steam"
  ];
}
