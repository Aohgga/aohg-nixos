# Legion 的 home 入口：用户模块，import 进 hjem.users.<user>。
{
  imports = [
    ./desktop/fonts.nix
    ./desktop/umbriel.nix

    ../../../home/apps/browser/glide.nix
    ../../../home/apps/browser/zen-browser.nix
    ../../../home/desktop/input/wl-kbptr.nix
  ];
}
