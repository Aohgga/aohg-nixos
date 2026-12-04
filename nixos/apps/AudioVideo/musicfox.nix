{ pkgs, ... }:
{
  aohg.packages = [ pkgs.go-musicfox ];

  aohg.persistence.home.directories = [
    ".config/go-musicfox"
    ".local/share/go-musicfox"
    ".local/state/go-musicfox"
  ];
}
