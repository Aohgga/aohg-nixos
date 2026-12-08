# 用户模块：fish 的用户级配置（系统级登录 shell 在 nixos/system/core/user.nix）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.fish ];

  # bash 历史属于 shell 配置（原 core/environment.nix 的持久化条目）。
  aohg.persistence.home.files = [ ".bash_history" ];
  aohg.home.users.aohg = 
{
  xdg.config.files."fish/config.fish".text = ''
    function fish_greeting
    end

    # 用户级手装工具（AppImage、pip --user 等）
    fish_add_path $HOME/.local/bin

    # 追加到末尾：~/.cargo/bin 里也有 reims-ctl，放前面会遮住
    # /etc/profiles/per-user 里负责设 LD_LIBRARY_PATH 的包装器。
    fish_add_path --append $HOME/.cargo/bin
  '';
};
  aohg.persistence.home.directories = [
    ".cache/fish"
    ".config/environment.d"
    ".config/fish"
    ".local/bin"
    ".local/share/fish"
  ];
}
