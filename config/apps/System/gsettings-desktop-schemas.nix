{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [ gsettings-desktop-schemas ];
}
