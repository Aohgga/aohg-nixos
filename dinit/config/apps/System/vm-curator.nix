{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.vm-curator
  ];
    aohg.persistence.home.directories = [
      ".config/vm-curator"
      "vm-space"
    ];
}
