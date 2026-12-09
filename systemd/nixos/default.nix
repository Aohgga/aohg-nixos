# 通用 NixOS 模块：两台机器都引入。单机专属模块由 hosts/<Host>/default.nix 引入。
{
  imports = [
    # system/aohg
    ./system/aohg/primary-user.nix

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

    # system/persistence
    ./system/persistence/aohg.nix
    ./system/persistence/btrfs-wipe.nix
    ./system/persistence/impermanence.nix

    # system/security
    ./system/security/agenix.nix
    ./system/security/security.nix

    # system/services
    ./system/services/dsh.nix
    ./system/services/hardware-tuning.nix

    # system/storage
    ./system/storage/fstrim.nix
    ./system/storage/journald.nix

    # system/tools
    ./system/tools/nrs.nix
    ./system/tools/update-notify.nix

    # desktop/display
    ./desktop/display/display-manager.nix
    ./desktop/display/umbriel.nix

    # desktop/input
    ./desktop/input/input-method.nix

    # desktop/theme
    ./desktop/theme/fonts.nix
    ./desktop/theme/theme.nix

    # apps/AudioVideo
    ./apps/AudioVideo/bilibili-tui.nix
    ./apps/AudioVideo/gpu-screen-recorder.nix
    ./apps/AudioVideo/mpv.nix
    ./apps/AudioVideo/musicfox.nix
    ./apps/AudioVideo/wiremix.nix

    # apps/Development
    ./apps/Development/android-tools.nix
    ./apps/Development/editor.nix
    ./apps/Development/jq.nix
    ./apps/Development/wev.nix

    # apps/Education
    ./apps/Education/ttyper.nix

    # apps/Game
    ./apps/Game/prismlauncher.nix

    # apps/Graphics
    ./apps/Graphics/swayimg.nix

    # apps/Network
    ./apps/Network/localsend.nix
    ./apps/Network/qbittorrent.nix
    ./apps/Network/wget.nix
    ./apps/Network/yt-dlp.nix

    # apps/Office
    ./apps/Office/bookokrat.nix
    ./apps/Office/glow.nix

    # apps/Settings
    ./apps/Settings/appimage-manager.nix

    # apps/System
    ./apps/System/bluetui.nix
    ./apps/System/btop.nix
    ./apps/System/fastfetch.nix
    ./apps/System/fetch.nix
    ./apps/System/fish.nix
    ./apps/System/kitty.nix
    ./apps/System/luciole.nix
    ./apps/System/nvtop.nix
    ./apps/System/resources.nix
    ./apps/System/vm-curator.nix
    ./apps/System/yazi.nix

    # apps/Utility
    ./apps/Utility/app2unit.nix
    ./apps/Utility/tree.nix
  ];
}
