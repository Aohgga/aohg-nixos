# 共享应用：每个应用一个文件（包 + 它的 aohg.home 配置）。
# 下面这个 bundle 是两个主机都会 import 的内容；主机专属的应用
# （如 Mech 的 lact、helium、splayer-next、jellyfin-mpv-shim）放在
# hosts/<host>/config/apps/ 里，由主机自己 import。
{ ... }:
{
  imports = [
    ./Audio/musicfox.nix
    ./Audio/wiremix.nix
    ./Development/android-tools.nix
    ./Development/gcc.nix
    ./Development/jdk.nix
    ./Development/jq.nix
    ./Development/neovim.nix
    ./Development/nil.nix
    ./Development/nixd.nix
    ./Development/opencode.nix
    ./Development/zed-editor.nix
    ./Education/ttyper.nix
    ./Game/prismlauncher.nix
    ./Graphics/swayimg.nix
    ./Network/localsend.nix
    ./Network/mihomo.nix
    ./Network/qbittorrent.nix
    ./Network/wget.nix
    ./Network/yt-dlp.nix
    ./Office/bookokrat.nix
    ./Office/elyoffice.nix
    ./Office/glow.nix
    ./System/bluetui.nix
    ./System/btop.nix
    ./System/flatpak.nix
    ./System/luciole.nix
    ./System/nvtop.nix
    ./System/resources.nix
    ./System/virtualbox.nix
    ./System/vm-curator.nix
    ./Terminal/elyterminal.nix
    ./Terminal/fish.nix
    ./Terminal/kitty.nix
    ./Terminal/yazi.nix
    ./Utility/dsh-skills.nix
    ./Utility/dsh-tui.nix
    ./Utility/fastfetch.nix
    ./Utility/fetch.nix
    ./Utility/tree.nix
    ./Utility/wev.nix
    ./Utility/wl-kbptr.nix
    ./Video/bilibili-tui.nix
    ./Video/gpu-screen-recorder.nix
    ./Video/mpv.nix
  ];
}
