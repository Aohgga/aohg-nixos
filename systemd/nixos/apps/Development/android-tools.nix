{ pkgs, ... }:
{
  aohg.packages = [ pkgs.android-tools ];

  aohg.persistence.home.directories = [
    ".android"
  ];
}
