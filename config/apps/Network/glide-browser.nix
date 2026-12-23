{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.glide-browser
  ];
  aohg.persistence.home.directories = [
    ".config/glide"
    ".mozilla/glide"
  ];
}
