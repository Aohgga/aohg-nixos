# 用户模块：kitty 终端。字体直接写在这里。
{
  pkgs,
  ...
}:
{
  environment.systemPackages = [ pkgs.kitty-wrapper ];
  aohg.home =
    let
      font = {
        name = "Maple Mono NL NF CN";
        size = 10;
      };
    in
    {
      xdg.config.files = {
        "kitty/kitty.conf".text = ''
          font_family ${font.name}
          font_size ${toString font.size}
          shell_integration no-rc

          background_blur 1
          background_opacity 0.6
          include themes/noctalia.conf
          initial_window_height 768
          initial_window_width 1024
          remember_window_size no
          shell fish
          window_margin_width 5
          window_padding_width 3 10 3
        '';

        # kitty 的 fish 集成：路径用 kitty 运行时提供的 $KITTY_INSTALLATION_DIR，
        # 不要写死 ${pkgs.kitty}/share/...（那底下没有 shell-integration，脚本在 lib/kitty 里）。
        "fish/conf.d/kitty-shell-integration.fish".text = ''
          if set -q KITTY_INSTALLATION_DIR
              set --global KITTY_SHELL_INTEGRATION enabled
              source "$KITTY_INSTALLATION_DIR/shell-integration/fish/vendor_conf.d/kitty-shell-integration.fish"
              set --prepend fish_complete_path "$KITTY_INSTALLATION_DIR/shell-integration/fish/vendor_completions.d"
          end
        '';
      };
    };
}
