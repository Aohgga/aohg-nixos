# 通用 NixOS 模块：两台机器都引入。单机专属模块由 hosts/<Host>/default.nix 引入。
{
  imports = [
    # system/boot
    ./system/boot/boot.nix

    # system/core
    ./system/core/environment.nix
    ./system/core/hjem.nix
    ./system/core/nix.nix
    ./system/core/overlays.nix
    ./system/core/user.nix

    # system/locale
    ./system/locale/i18n.nix

    # system/network
    ./system/network/networking.nix
    ./system/network/proxy.nix

    # system/security
    ./system/security/agenix.nix
    ./system/security/security.nix

    # system/services
    ./system/services/appimage.nix
    ./system/services/dsh.nix
    ./system/services/flatpak.nix
    ./system/services/hardware-tuning.nix

    # system/storage
    ./system/storage/fstrim.nix
    ./system/storage/journald.nix
    ./system/storage/persistence.nix

    # system/tools
    ./system/tools/nrs.nix

    # desktop/display
    ./desktop/display/display-manager.nix
    ./desktop/display/umbriel.nix

    # desktop/input
    ./desktop/input/input-method.nix

    # desktop/theme
    ./desktop/theme/fonts.nix
    ./desktop/theme/theme.nix

    # apps/cli
    ./apps/cli/vm-curator.nix

    # apps/file
    ./apps/file/luciole.nix

    # apps/media
    ./apps/media/gpu-screen-recorder.nix
    ./apps/media/mpv.nix
    ./apps/media/swayimg.nix

    # apps/net
    ./apps/net/localsend.nix
  ];
}
