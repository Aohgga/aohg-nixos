{ pkgs, ... }:
{
  aohg.packages = [ pkgs.jellyfin-mpv-shim ];

  aohg.persistence.home.directories = [
    ".config/jellyfin-mpv-shim"
  ];
}
