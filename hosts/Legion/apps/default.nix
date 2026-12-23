{ pkgs, ... }:
{
  imports = [
    ../../../config/apps
    ../../../config/apps/Game/protontricks.nix
    ../../../config/apps/Game/steam.nix
    ../../../config/apps/Network/glide-browser.nix
    ../../../config/apps/Network/zen-browser.nix
  ];

  aohg.apps.swayimg.package = pkgs.swayimg-legion;
}
