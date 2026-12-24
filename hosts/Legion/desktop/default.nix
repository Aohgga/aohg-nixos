{ ... }:
{
  imports = [
    ./theme.nix
    ./fonts.nix
    ./kitty.nix
    ../../../config/desktop/mouselook.nix
    ./umbriel
    ./greeter.nix
    ../../../config/desktop/ydotool.nix
  ];

}
