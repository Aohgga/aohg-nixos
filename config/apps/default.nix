# 共享应用：每个应用一个文件（包 + 它的 aohg.home 配置）。
# 该 bundle 供 Mech/Legion 导入；TB321FU 按需导入单个共享文件。
{ ... }:
{
  imports = [
    ./Audio/musicfox.nix
    ./Audio/wiremix.nix
    ./Development/android-tools.nix
    ./Development/jq.nix
    ./Development/neovim.nix
    ./Development/opencode.nix
    ./Development/zed-editor.nix
    ./Education/ttyper.nix
    ./Game/prismlauncher.nix
    ./Graphics/swayimg.nix
    ./Network/localsend.nix
    ./Network/mihomo.nix
    ./Network/qbittorrent.nix
    ./Network/wget.nix
    ./Office/bookokrat.nix
    ./Office/elyoffice.nix
    ./Office/glow.nix
    ./System/bluetui.nix
    ./System/btop.nix
    ./System/flatpak.nix
    ./System/luciole.nix
    ./System/nvtop.nix
    ./System/resources.nix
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
