{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.ydotool
  ];
}
