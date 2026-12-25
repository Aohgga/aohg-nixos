{ ... }:
{
  imports = [
    ../../../config/apps
    ../../../config/apps/Network/helium.nix
    ../../../config/apps/Network/bolttorrent.nix
    ../../../config/apps/Video/splayer-next.nix
    ../../../config/apps/Video/jellyfin-mpv-shim.nix
  ];
}
