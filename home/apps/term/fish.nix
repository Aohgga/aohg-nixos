# 用户模块：fish 的用户级配置（系统级登录 shell 在 nixos/system/core/user.nix）。
{
  xdg.config.files."fish/config.fish".text = ''
    function fish_greeting
    end

    # reims-ctl 装在 ~/.cargo/bin
    fish_add_path $HOME/.cargo/bin
  '';
}
