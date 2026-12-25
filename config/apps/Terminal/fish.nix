# 用户模块：fish 的用户级配置（系统级登录 shell 在 config/system/core/user.nix）。
{ pkgs, ... }:
{
  programs.fish = {
    enable = true;
    package = pkgs.fish;
  };

  aohg.persistence.home.files = [
    { file = ".bash_history"; method = "symlink"; }
    { file = ".bashrc"; method = "symlink"; }
    { file = ".bash_profile"; method = "symlink"; }
  ];
  aohg.home.xdg.config.files."fish/config.fish".text = ''
    function fish_greeting
    end

    # 用户级手装工具（AppImage、pip --user 等）
    fish_add_path $HOME/.local/bin

    # 追加到末尾：~/.cargo/bin 里也有 reims-ctl，放前面会遮住
    # /etc/profiles/per-user 里负责设 LD_LIBRARY_PATH 的包装器。
    fish_add_path --append $HOME/.cargo/bin
  '';
  aohg.persistence.home.directories = [
    ".cache/fish"
    ".config/environment.d"
    ".config/fish"
    ".local/bin"
    ".local/share/fish"
  ];
}
