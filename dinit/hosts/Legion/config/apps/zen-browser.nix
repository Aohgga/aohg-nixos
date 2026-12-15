{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.zen-browser
  ];
  aohg.persistence.home.directories = [
    ".config/zen"
  ];
}
