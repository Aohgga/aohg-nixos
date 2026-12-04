{ pkgs, ... }:
{
  aohg.packages = [ pkgs.helium ];

  aohg.persistence.home.directories = [
    ".config/net.imput.helium"
  ];
}
