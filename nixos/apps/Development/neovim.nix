{ aohgPkgs, ... }:
{
  environment.systemPackages = [
    aohgPkgs.neovim
  ];

  # 编辑器/开发工具的 home 根文件（原 editor.nix 的持久化条目）。
  aohg.persistence.home.files = [ ".gitconfig" ];
}
