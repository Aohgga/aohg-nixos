{ pkgs, ... }:
{
  aohg.packages = [ pkgs.wiremix ];

  aohg.persistence.home.directories = [
    ".local/state/wireplumber"
  ];
}
