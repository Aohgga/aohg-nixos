{ config, pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    qemu_kvm
    vm-curator
  ];
  users.extraGroups.kvm.members = [ config.local.primaryUser.name ];
}
