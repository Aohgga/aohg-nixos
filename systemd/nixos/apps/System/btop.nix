{ pkgs, ... }:
{
  aohg.packages = [ pkgs.btop ];

  aohg.persistence.home.directories = [
    ".config/btop"
  ];
}
