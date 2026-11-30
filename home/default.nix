# 通用 home 组合根：把用户模块 import 进 hjem.users.<user>。
# 下面的文件都是「用户模块」——直接写 packages / xdg.*.files，不写 hjem.users.<user> 前缀。
{ config, lib, pkgs, ... }:
let
  user = config.local.primaryUser.name;
in
{
  # 自定义选项：界面字体。放在 NixOS 侧，因为 home 模块只能读 osConfig。
  options.local.fonts.gtk = lib.mkOption {
    type = lib.types.submodule {
      options = {
        name = lib.mkOption { type = lib.types.str; };
        size = lib.mkOption { type = lib.types.int; };
      };
    };
    default = {
      name = "苹方-简";
      size = 10;
    };
  };

  options.local.fonts.kitty = lib.mkOption {
    type = lib.types.submodule {
      options = {
        name = lib.mkOption { type = lib.types.str; };
        package = lib.mkOption { type = lib.types.package; };
        size = lib.mkOption { type = lib.types.int; };
      };
    };
    default = {
      name = "Maple Mono NL NF CN";
      package = pkgs.maple-mono.NL-NF-CN-unhinted;
      size = 10;
    };
  };

  config.hjem.users.${user}.imports = [
    # core
    ./core/user.nix

    # desktop/display
    ./desktop/display/umbriel.nix

    # desktop/input
    ./desktop/input/input-method.nix

    # desktop/theme
    ./desktop/theme/theme.nix

    # apps/cli
    ./apps/cli/cli.nix

    # apps/editor
    ./apps/editor/editor.nix

    # apps/game
    ./apps/game/prismlauncher.nix

    # apps/media
    ./apps/media/bilibili-tui.nix
    ./apps/media/mpv.nix
    ./apps/media/musicfox.nix
    ./apps/media/swayimg.nix

    # apps/net
    ./apps/net/qbittorrent.nix

    # apps/office
    ./apps/office/bookokrat.nix

    # apps/term
    ./apps/term/fish.nix
    ./apps/term/kitty.nix
    ./apps/term/ttyper.nix
    ./apps/term/yazi.nix
  ];
}
