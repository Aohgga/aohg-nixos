# 组合根：全部功能 aspect 聚合成 common，由 den.aspects.aohg（user）include。
# user 侧 include 让双 class aspect 两边同时生效：homeManager 进 home-manager，
# nixos 内容经 user→host transition 进 host。host 只 include 单机硬件与专属功能。
{ den, ... }:
{
  den.aspects.common = {
    includes = [
      # system/boot
      den.aspects.boot

      # system/core
      den.aspects.environment
      den.aspects.home-manager
      den.aspects.nix
      den.aspects.overlays
      den.aspects.user

      # system/locale
      den.aspects.i18n

      # system/network
      den.aspects.networking
      den.aspects.proxy

      # system/security
      den.aspects.agenix
      den.aspects.security

      # system/services
      den.aspects.appimage
      den.aspects.dsh
      den.aspects.hardware-tuning

      # system/storage
      den.aspects.fstrim
      den.aspects.journald
      den.aspects.persistence

      # system/tools
      den.aspects.nrs

      # desktop/display
      den.aspects.display-manager
      den.aspects.umbriel

      # desktop/input
      den.aspects.input-method

      # desktop/theme
      den.aspects.fonts
      den.aspects.theme

      # apps/cli
      den.aspects.cli
      den.aspects.vm-curator

      # apps/editor
      den.aspects.editor

      # apps/file
      den.aspects.luciole

      # apps/game
      den.aspects.prismlauncher

      # apps/media
      den.aspects.bilibili-tui
      den.aspects.bookokrat
      den.aspects.gpu-screen-recorder
      den.aspects.mpv
      den.aspects.musicfox
      den.aspects.swayimg

      # apps/net
      den.aspects.localsend
      den.aspects.qbittorrent

      # apps/office
      den.aspects.ely-office

      # apps/term
      den.aspects.fish
      den.aspects.kitty
      den.aspects.ttyper
      den.aspects.yazi
    ];
  };
}
