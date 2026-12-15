{ pkgs, ... }:
{
  # 32 位 Steam/Proton 需要 32 位 GL/Vulkan 和 ALSA 插件；systemd 的
  # programs.steam 模块会自动设置这些，dinit 版需要显式打开。
  hardware.graphics.enable32Bit = true;
  programs.pipewire.alsa.support32Bit = true;

  environment.systemPackages = [
    pkgs.steam
    pkgs.steam.run
    pkgs.protonplus
  ];
  aohg.persistence.home.directories = [
    ".aspnet"
    ".local/share/Steam"
    ".local/share/umu"
    ".steam"
  ];
}
