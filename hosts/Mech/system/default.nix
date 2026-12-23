{ ... }:
{
  imports = [
    ../../../modules/services/dsh.nix
    ./boot.nix
    ./filesystem-cron.nix
    ./persistence.nix
    ./activation.nix
  ];

  dinit.enable = true;
  dinit.initrd.enable = true;
  dinit.turnstile.enable = true;
  services.dinit-health.enable = true;
  programs.plymouth.enable = true;
}
