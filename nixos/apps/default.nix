# 共享应用：每个应用一个文件（包 + 它的 hjem 配置）。
# 下面这个 bundle 是两个主机都会 import 的内容；
# 少数重型/可选应用（System/lact、System/virtualbox）
# 由需要它们的主机显式 import。
{ ... }:
{
  imports = [
    ./AudioVideo/bilibili-tui.nix
    ./AudioVideo/gpu-screen-recorder.nix
    ./AudioVideo/jellyfin-mpv-shim.nix
    ./AudioVideo/mpv.nix
    ./AudioVideo/musicfox.nix
    ./AudioVideo/splayer-next.nix
    ./AudioVideo/wiremix.nix
    ./Desktop/mihomo.nix
    ./Desktop/wl-kbptr.nix
    ./Desktop/ydotool.nix
    ./Development/android-tools.nix
    ./Development/gcc.nix
    ./Development/jdk.nix
    ./Development/jq.nix
    ./Development/neovim.nix
    ./Development/nil.nix
    ./Development/nixd.nix
    ./Development/zed-editor.nix
    ./Education/ttyper.nix
    ./Game/prismlauncher.nix
    ./Game/protontricks.nix
    ./Game/steam.nix
    ./Graphics/swayimg.nix
    ./Network/glide-browser.nix
    ./Network/helium.nix
    ./Network/localsend.nix
    ./Network/qbittorrent.nix
    ./Network/wev.nix
    ./Network/wget.nix
    ./Network/yt-dlp.nix
    ./Network/zen-browser.nix
    ./Office/bookokrat.nix
    ./Office/glow.nix
    ./Settings/appimage-manager.nix
    ./Settings/flatpak.nix
    ./Settings/qtengine.nix
    ./System/bluetui.nix
    ./System/btop.nix
    ./System/fastfetch.nix
    ./System/fetch.nix
    ./System/fish.nix
    ./System/jellyfin.nix
    ./System/kitty.nix
    ./System/lact.nix
    ./System/luciole.nix
    ./System/nvtop.nix
    ./System/resources.nix
    ./System/virtualbox.nix
    ./System/vm-curator.nix
    ./System/yazi.nix
    ./Utility/mouselook.nix
    ./Utility/reims-ctl.nix
    ./Utility/tree.nix
  ];
}
