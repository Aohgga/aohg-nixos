{ ... }:
{
  environment.sessionVariables = {
    EDITOR = "nvim";
    SYSTEMD_TINT_BACKGROUND = "0";
    GTK_CSD = "0";
    GTK_USE_PORTAL = "1";
    MOZ_ENABLE_WAYLAND = "1";
  };
  programs.nix-ld.enable = true;

  aohg.persistence.home.directories = [
    ".cache/fish"
    ".config/environment.d"
    ".config/fish"
    ".local/bin"
    ".local/share/fish"
  ];

  aohg.persistence.home.files = [
    ".bash_history"
  ];

  aohg.persistence.system.directories = [
    "/var/lib/systemd"
  ];
}
