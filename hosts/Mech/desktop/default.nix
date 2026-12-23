{ ... }:
{
  imports = [
    ./fonts.nix
    ./greeter.nix
    ./umbriel.nix
  ];

  programs.umbriel.dinit-health.enable = true;
  programs.noctalia.dinit-health.enable = true;
}
