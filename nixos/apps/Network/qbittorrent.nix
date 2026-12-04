{ pkgs, ... }:
{
  aohg.packages = [ pkgs.qbittorrent-enhanced ];

  aohg.persistence.home.directories = [
    ".config/qBittorrent"
    ".local/share/qBittorrent"
  ];
}
