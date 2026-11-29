# Den 组装层：把功能 aspect 聚合为 base / desktop / home 三段。
# Den 语义：host aspect 的 homeManager 内容不会进 users（见 Home Environments 指南），
# 所以这里拆成三段：
#   base   —— 纯 nixos 功能，由 host include
#   desktop—— 纯 nixos 桌面部分，由 host include
#   home   —— 用户侧（HM 为主 + 双 class aspect），由 den.aspects.aohg include；
#             双 class aspect 的 nixos 内容经 user→host transition 进入 host。
{ den, ... }:
{
  den.aspects.base = {
    includes = [
      # system/storage
      den.aspects.persistence
      den.aspects.fstrim
      den.aspects.journald

      # system/boot
      den.aspects.boot

      # system/services
      den.aspects.hardware-tuning
      den.aspects.dsh
      den.aspects.appimage

      # system/network
      den.aspects.networking
      den.aspects.proxy

      # system/security
      den.aspects.agenix
      den.aspects.security

      # system/core
      den.aspects.environment
      den.aspects.nix
      den.aspects.overlays
      den.aspects.home-manager

      # system/locale
      den.aspects.i18n

      # desktop/theme
      den.aspects.fonts

      # apps
      den.aspects.gpu-screen-recorder
      den.aspects.luciole
      den.aspects.localsend

      # apps/cli
      den.aspects.vm-curator
    ];
  };

  den.aspects.desktop = {
    includes = [
      # desktop/display
      den.aspects.display-manager
    ];
  };

  den.aspects.home = {
    includes = [
      # 用户侧功能（HM 为主）
      den.aspects.fish
      den.aspects.kitty
      den.aspects.ttyper
      den.aspects.yazi
      den.aspects.bilibili-tui
      den.aspects.bookokrat
      den.aspects.mpv
      den.aspects.musicfox
      den.aspects.swayimg
      den.aspects.cli
      den.aspects.editor
      den.aspects.prismlauncher
      den.aspects.qbittorrent
      den.aspects.ely-office

      # system/core + system/tools（双 class）
      den.aspects.user
      den.aspects.nrs

      # desktop（双 class：HM 部分进 user，nixos 部分经 transition 进 host）
      den.aspects.umbriel
      den.aspects.input-method
      den.aspects.theme
    ];
  };
}
