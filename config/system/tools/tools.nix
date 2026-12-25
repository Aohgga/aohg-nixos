# 本仓库每台机器都会装的基础 CLI 工具。
{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    xdg-user-dirs
    wget
    jq
    tree
    glow
    fastfetch
    fetch
    ripgrep
    fd
    wev
    _7zz
  ];

  aohg.persistence.home.directories = [
    ".config/aohg-nixos"
    ".config/fastfetch"
  ];

}
