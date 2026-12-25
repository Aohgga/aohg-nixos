{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    neovim
    gcc
    nil
    nixd
  ];

  # 原 editor.nix 的持久化条目（编辑器/开发工具）。
  aohg.persistence.home.directories = [
    ".config/nvim"
    ".local/share/nvim"
    ".local/state/nvim"
  ];
  aohg.persistence.home.files = [
    { file = ".gitconfig"; method = "symlink"; }
  ];
}
