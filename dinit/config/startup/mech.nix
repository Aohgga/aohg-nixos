# 启动清单（Mech 专属），由 hosts/Mech/default.nix 引入。
{ ... }:
{
  programs.virtualbox.enable = true;
  programs.virtualbox.vboxnet0.enable = true;
  services.flatpak.enable = true;
  services.lact.enable = true;
}
