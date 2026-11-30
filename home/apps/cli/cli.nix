# 用户模块：命令行工具。
{ pkgs, ... }:
{
  packages = with pkgs; [
    android-tools
    app2unit
    bluetui
    btop
    fastfetch
    fetch
    glow
    jq
    nvtop
    resources
    tree
    wev
    wget
    wiremix
  ];
}
