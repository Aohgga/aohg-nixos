{ pkgs, ... }:
{
  aohg.packages = [ pkgs.bookokrat ];

  aohg.persistence.home.directories = [
    ".config/bookokrat"
    ".local/share/bookokrat"
    ".local/state/bookokrat"
  ];
}
