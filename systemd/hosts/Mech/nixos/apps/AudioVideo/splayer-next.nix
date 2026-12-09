{ pkgs, ... }:
{
  aohg.packages = [ pkgs.splayer-next ];

  aohg.persistence.home.directories = [
    ".config/SPlayer-Next"
  ];
}
