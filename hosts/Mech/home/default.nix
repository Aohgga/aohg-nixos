# Mech 的 home 入口：用户模块，import 进 hjem.users.<user>。
{
  imports = [
    ./apps/jellyfin-mpv-shim.nix
    ./apps/reims-ctl.nix
    ./desktop/umbriel.nix

    ../../../home/apps/browser/helium.nix
    ../../../home/apps/media/splayer-next.nix
  ];
}
