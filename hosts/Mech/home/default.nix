# Mech 的 home 入口：用户模块，import 进 hjem.users.<user>。
{
  imports = [
    ./apps/AudioVideo/jellyfin-mpv-shim.nix
    ./desktop/umbriel.nix
  ];
}
