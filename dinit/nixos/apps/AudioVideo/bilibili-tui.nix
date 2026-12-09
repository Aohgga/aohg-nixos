{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.bilibili-tui
  ];
    aohg.persistence.home.directories = [
      ".config/bilibili-tui"
    ];
}
