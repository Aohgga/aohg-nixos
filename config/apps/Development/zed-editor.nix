{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.zed-editor
  ];
  aohg.persistence.home.directories = [
    ".config/zed"
    ".local/share/zed"
  ];
}
