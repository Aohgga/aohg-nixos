{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.bilibili-tui
  ];
}
