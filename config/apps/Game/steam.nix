{ pkgs, ... }:
{
  # 32 位 Steam/Proton 需要 32 位 GL/Vulkan 和 ALSA 插件。
  hardware.graphics.enable32Bit = true;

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
