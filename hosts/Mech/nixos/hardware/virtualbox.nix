# Mech：VirtualBox 宿主机（USB 直通需要 vboxusers 组）。
{ ... }:
{
  programs.virtualbox = {
    enable = true;
    enableExtensionPack = true;
  };

  users.users.aohg.extraGroups = [ "vboxusers" ];
}
