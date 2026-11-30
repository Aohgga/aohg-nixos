# 用户模块：编辑器和 nix 工具。
# nvim 的 LazyVim 配置由用户自己管（~/.config/nvim 已持久化），zed 同理。
{ pkgs, ... }:
{
  packages = with pkgs; [
    gcc
    git
    neovim
    nil
    nixd
    nixfmt
    statix
    zed-editor
  ];
}
