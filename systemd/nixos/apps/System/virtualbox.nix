# 只在 Mech 启用（hosts/Mech/default.nix 引入）。上游 virtualbox-host.nix 已改用
# virtualboxHardened 覆写 kernel 模块，与 kernel.nix 的形参一致。
{ config, ... }:
{
  aohg.primaryUser.extraGroups = [ "vboxusers" ];

  virtualisation.virtualbox.host = {
    enable = true;
    enableExtensionPack = true;
    enableHardening = true;
    enableKvm = false;
    addNetworkInterface = true;
  };

  aohg.persistence.home.directories = [
    ".config/VirtualBox"
  ];
}
