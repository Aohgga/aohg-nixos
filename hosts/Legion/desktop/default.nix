{ ... }:
{
  imports = [
    ../../../config/desktop/cursors.nix
    ./fonts.nix
    ./kitty-fonts.nix
    ../../../config/desktop/mouselook.nix
    ./umbriel
    ./greeter.nix
    ../../../config/desktop/ydotool.nix
  ];

  programs.umbriel.dinit-health.enable = true;
  programs.noctalia.dinit-health.enable = true;
  programs.ydotool.dinit-health.enable = true;
}
