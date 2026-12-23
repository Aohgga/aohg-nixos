{ ... }:
{
  imports = [
    ../../../modules/services/dsh.nix
    ./persistence-stage2.nix
    ./boot.nix
    ./filesystem.nix
    ./xdg-dirs.nix
    ./jellyfin.nix
  ];

  dinit.enable = true;
  dinit.initrd.enable = true;
  dinit.turnstile.enable = true;
  services.dinit-health.enable = true;
  programs.plymouth.enable = true;
}
