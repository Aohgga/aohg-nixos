{ aohgPkgs, ... }:
{
  environment.systemPackages = [
    aohgPkgs.zed-editor
  ];
  aohg.persistence.home.directories = [
    ".config/zed"
    ".local/share/zed"
  ];
}
