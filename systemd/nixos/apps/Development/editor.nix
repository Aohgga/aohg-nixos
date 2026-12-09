{ pkgs, ... }:
{
  aohg.packages = with pkgs; [
    gcc
    git
    neovim
    nil
    nixd
    zed-editor
  ];

  aohg.persistence.home.directories = [
    ".config/nvim"
    ".config/zed"
    ".local/share/nvim"
    ".local/share/zed"
    ".local/state/nvim"
  ];

  aohg.persistence.home.files = [
    ".gitconfig"
  ];
}
