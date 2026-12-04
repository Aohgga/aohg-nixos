{ config, pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    qemu_kvm
    vm-curator
  ];
  users.groups.kvm = { };

  aohg.primaryUser.extraGroups = [ "kvm" ];

  aohg.persistence.home.directories = [
    ".config/vm-curator"
    "vm-space"
  ];
}
