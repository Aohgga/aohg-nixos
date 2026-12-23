{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.helium
  ];
  aohg.persistence.home.directories = [
    ".config/net.imput.helium"
  ];
}
