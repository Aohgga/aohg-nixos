{ ... }:
{
  imports = [
    ../../../config/apps/System/flatpak.nix
    ../../../config/apps/Development/zed-editor.nix
    ../../../config/apps/Audio/musicfox.nix
    ../../../config/apps/Audio/wiremix.nix
    ../../../config/apps/Terminal/kitty.nix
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
    ../../../config/apps/Office/elyoffice.nix
    ../../../modules/tb321fu/apps/denial.nix
    ../../../modules/tb321fu/apps/droidloom.nix
    ../../../modules/tb321fu/apps/tb321fu-steam.nix
    ../../../modules/tb321fu/nixpkgs-pin.nix
  ];

  programs.antimicrox.enable = true;
  programs.denial.enable = true;
  programs.droidloom.enable = true;
  programs.droidloom.microg = true;
  tb321fu.apps.steam.enable = true;
  environment.sessionVariables.DENIAL_NO_HARDWARE_CURSOR = "1";
  # 平板未导入 dsh-skills.nix；DSH 的登录 key、会话和工作区索引都在 ~/.dsh。
  aohg.persistence.home.directories = [
    { directory = ".dsh"; mode = "0700"; }
    ".local/share/Steam"
    ".steam"
  ];
  aohg.persistence.system.directories = [
    "/usr/lib/droidloom"
    "/usr/share/guestos"
    "/var/lib/denial-fex-guestos"
    "/var/lib/droidloom"
  ];
}
