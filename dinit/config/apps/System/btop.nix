{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.btop
  ];
    aohg.persistence.home.directories = [
      ".config/btop"
    ];
}
