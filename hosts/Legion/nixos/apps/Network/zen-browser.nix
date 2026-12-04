{ pkgs, ... }:
{
  aohg.packages = [ pkgs.zen-browser ];

  aohg.persistence.home.directories = [
    ".config/zen"
  ];
}
