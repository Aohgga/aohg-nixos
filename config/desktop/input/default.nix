# 共享桌面输入配置。
{ ... }:
{
  aohg.desktop.input.enable = true;
  aohg.desktop.input.fcitx5.enable = true;
  aohg.desktop.input.sshAgent.enable = true;
  aohg.desktop.input.healthCheck.enable = true;
  aohg.desktop.input.dinit-health.enable = true;

  imports = [
    ./input.nix
  ];
}
