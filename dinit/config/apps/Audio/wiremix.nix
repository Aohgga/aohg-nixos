{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.wiremix
  ];
    aohg.persistence.home.directories = [
      ".local/state/wireplumber"
    ];
}
