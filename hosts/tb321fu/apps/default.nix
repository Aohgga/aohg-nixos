{ ... }:
{
  imports = [
    ../../../config/apps/System/flatpak.nix
    ../../../config/apps/Development/zed-editor.nix
    ../../../config/apps/Audio/musicfox.nix
    ../../../config/apps/Audio/wiremix.nix
    ../../../config/apps/Terminal/kitty.nix
    ../../../config/apps/Terminal/elyterminal.nix
    ../../../config/apps/Network/localsend.nix
    ../../../config/apps/Network/helium.nix
    ../../../config/apps/Network/bolttorrent.nix
    ../../../config/apps/Development/git.nix
    ../../../config/apps/Development/neovim.nix
    ../../../config/apps/Graphics/swayimg.nix
    ../../../config/apps/Video/mpv.nix
    ../../../config/apps/Video/splayer-next.nix
    ../../../config/apps/System/btop.nix
    ../../../config/apps/Terminal/fish.nix
    ../../../config/apps/System/luciole.nix
    ../../../config/apps/Terminal/yazi.nix
    ../../../modules/tb321fu/apps/denial-apps.nix
    ../../../modules/tb321fu/apps/denial.nix
    ../../../modules/tb321fu/apps/droidloom.nix
    ../../../modules/tb321fu/apps/tb321fu-steam.nix
  ];

  programs.antimicrox.enable = true;
  tb321fu.apps.denialApps.enable = true;
  programs.denial.enable = true;
  programs.droidloom.enable = true;
  programs.droidloom.gapps = true;
  tb321fu.apps.steam.enable = true;
  environment.sessionVariables.DENIAL_NO_HARDWARE_CURSOR = "1";
  aohg.persistence.home.directories = [ ".steam" ];
  aohg.persistence.system.directories = [
    "/usr/lib/droidloom"
    "/usr/share/guestos"
    "/var/lib/denial-fex-guestos"
    "/var/lib/droidloom"
  ];
}
