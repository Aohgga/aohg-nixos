{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.bolttorrent
  ];
  aohg.persistence.home.directories = [
    ".local/share/bolttorrent"
  ];
}
