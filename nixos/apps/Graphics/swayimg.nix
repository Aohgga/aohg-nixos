# 用户模块：swayimg 配色模板。
#
# 补丁修复点阵字体（WenQuanYi Bitmap Song 等）在 MONO bitmap 模式下的
# 字形偏移和逐位拷贝问题。旧 systemd 配置里只有 Legion 打了它；Mech 的
# 中文同样走点阵字体，所以这里改成两台共用。
{
  lib,
  pkgs,
  ...
}:
let
  swayimg = pkgs.swayimg.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ../../../patches/swayimg-mono-bitmap.patch ];
  });
in
{
  environment.systemPackages = [
    swayimg
  ];
  aohg.home.users.aohg = {
  # 配色跟着 noctalia 主题走：模板渲染到缓存目录，主题（壁纸）变化后重新渲染，
  # 下次启动 swayimg 生效。渲染结果是一个 Lua 片段，由系统配置里的 init.lua 载入。
  xdg.config.files = {
    "noctalia/templates/swayimg/colors.lua".text = ''
      swayimg.text.color = 0xff{{ colors.on_surface.default.hex_stripped }}
      swayimg.viewer.set_window_background(0x99{{ colors.surface.default.hex_stripped }})
      swayimg.gallery.window_color = 0x99{{ colors.surface.default.hex_stripped }}
      swayimg.gallery.unselected_color = 0xff{{ colors.surface_container.default.hex_stripped }}
      swayimg.gallery.selected_color = 0xff{{ colors.surface_container_high.default.hex_stripped }}
      swayimg.gallery.border_color = 0xff{{ colors.primary.default.hex_stripped }}
      swayimg.gallery.mark_color = 0xff{{ colors.primary.default.hex_stripped }}
    '';

    # 模板入口按应用追加到 umbriel 写的 config.toml 末尾（同 wl-kbptr 的做法），
    # 这样新加应用的主题配置不用回头改 umbriel.nix。
    "noctalia/config.toml".text = lib.mkAfter ''
      [theme.templates.user.swayimg]
      input_path  = "$XDG_CONFIG_HOME/noctalia/templates/swayimg/colors.lua"
      output_path = "$XDG_CACHE_HOME/noctalia/swayimg/colors.lua"
    '';
  };
};
}
