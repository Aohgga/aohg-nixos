{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.android-tools
  ];
    aohg.persistence.home.directories = [
      ".android"
    ];
}
