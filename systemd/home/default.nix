# 通用 home 组合根：把用户模块 import 进 hjem.users.<user>。
# 下面的文件都是「用户模块」——直接写 packages / xdg.*.files，不写 hjem.users.<user> 前缀。
{ config, ... }:
let
  user = config.aohg.primaryUser.name;
in
{
  config.hjem.users.${user}.imports = [
    # core
    ./core/user.nix

    # desktop/display
    ./desktop/display/umbriel.nix

    # desktop/input
    ./desktop/input/input-method.nix

    # desktop/theme
    ./desktop/theme/theme.nix

    # apps/AudioVideo
    ./apps/AudioVideo/mpv.nix
    ./apps/AudioVideo/musicfox.nix

    # apps/Education
    ./apps/Education/ttyper.nix

    # apps/Graphics
    ./apps/Graphics/swayimg.nix

    # apps/Office
    ./apps/Office/bookokrat.nix

    # apps/System
    ./apps/System/fish.nix
    ./apps/System/kitty.nix
    ./apps/System/yazi.nix
  ];
}
