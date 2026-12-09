{ pkgs, ... }:
{
  aohg.packages = [ pkgs.glide-browser ];

  aohg.persistence.home.directories = [
    ".config/glide"
    ".mozilla/glide"
  ];
}
