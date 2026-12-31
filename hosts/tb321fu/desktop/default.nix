{ pkgs, ... }:
{
  imports = [
    ./fonts.nix
    ./gtk.nix
    ../../../modules/tb321fu/desktop/tb321fu-mouselook.nix
    ../../../modules/tb321fu/desktop/tb321fu-noctalia-keypad.nix
    ../../../modules/tb321fu/desktop/tb321fu-umbriel.nix
    ./umbriel
    ../../../modules/tb321fu/desktop/tb321fu-session.nix
    ./niri.nix
  ];

  tb321fu.desktop.mouselook.enable = true;
  tb321fu.desktop.session.enable = true;
  tb321fu.desktop.umbriel.enable = true;
  services.displayManager.defaultSession = "umbriel";

  programs.umbriel.package = pkgs.tb321fu-umbriel;
  programs.umbriel.portalPackage = pkgs.tb321fu-xdg-desktop-portal-umbriel;
  xdg.portal.config.umbriel."org.freedesktop.impl.portal.Settings" = [ "umbriel" ];
  services.displayManager.noctalia-greeter.package = pkgs.tb321fu-noctalia-greeter;

  programs.ydotool.enable = true;
  hardware.uinput.enable = true;
  aohg.user.extraGroups = [ "ydotool" ];

  environment.systemPackages = [ pkgs.tb321fu-default-cursor pkgs.tb321fu-keypad ];

  aohg.persistence.home.directories = [ ".config/tb321fu-keypad" ];
}
