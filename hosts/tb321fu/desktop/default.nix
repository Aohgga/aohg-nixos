{ pkgs, ... }:
{
  imports = [
    ./fonts.nix
    ./gtk.nix
    ../../../modules/tb321fu/desktop/tb321fu-mouselook.nix
    ../../../modules/tb321fu/desktop/tb321fu-noctalia-keypad.nix
    ../../../modules/tb321fu/desktop/tb321fu-umbriel.nix
    ./umbriel-current.nix
    ../../../modules/tb321fu/desktop/tb321fu-session.nix
  ];

  tb321fu.desktop.mouselook.enable = true;
  tb321fu.desktop.session.enable = true;
  tb321fu.desktop.umbriel.enable = true;

  programs.umbriel.dinit-health.enable = true;
  programs.noctalia.dinit-health.enable = true;
  programs.umbriel.package = pkgs.tb321fu-umbriel;
  aohg.greeter.package = pkgs.tb321fu-noctalia-greeter;

  programs.ydotool.enable = true;
  programs.ydotool.dinit-health.enable = true;

  environment.systemPackages = [ pkgs.tb321fu-default-cursor ];
}
