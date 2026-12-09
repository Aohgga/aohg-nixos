{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.prismlauncher
  ];
    aohg.persistence.home.directories = [
      ".local/share/PrismLauncher"
    ];
}
