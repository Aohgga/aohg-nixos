# 用户模块：yazi 文件管理器。
{ pkgs, ... }:
{
  environment.systemPackages = [
    (pkgs.yazi.override {
      _7zz = pkgs._7zz-rar;
    })
  ];
  aohg.home =
    let
      toml = pkgs.formats.toml { };
    in
    {
      xdg.config.files = {
        "yazi/yazi.toml".source = toml.generate "yazi.toml" {
          mgr = {
            sort_by = "natural";
            mouse_events = [
              "click"
              "scroll"
            ];
          };
          preview = {
            # 够撑满预览面板即可；这块屏是 1920x1080，
            # 更大的值只会让预加载缓存和 CPU 开销成倍增加。
            max_width = 1920;
            max_height = 1080;
          };
          opener.edit = [
            {
              run = "\${EDITOR:-nvim} %s";
              desc = "$EDITOR";
              for = "unix";
              block = true;
            }
            {
              run = "code %s";
              desc = "code";
              for = "windows";
              orphan = true;
            }
            {
              run = "code -w %s";
              desc = "code (block)";
              for = "windows";
              block = true;
            }
          ];
        };

        # 配色由 noctalia 模板生成到 flavors/noctalia.yazi，这里只引用它。
        "yazi/theme.toml".source = toml.generate "theme.toml" {
          flavor = {
            dark = "noctalia";
            light = "noctalia";
          };
          icon = {
            conds = [ ];
            dirs = [ ];
            exts = [ ];
            files = [ ];
            globs = [ ];
          };
          mgr.border_symbol = " ";
        };

        # yazi 的 `y` 包装：退出后把当前目录带回来。
        "fish/functions/y.fish".text = ''
          function y
              set tmp (mktemp -t "yazi-cwd.XXXXXX")
              yazi $argv --cwd-file="$tmp"
              if set cwd (command cat -- "$tmp"); and [ -n "$cwd" ]; and [ "$cwd" != "$PWD" ]
                  builtin cd -- "$cwd"
              end
              rm -f -- "$tmp"
          end
        '';
      };
    };
  aohg.persistence.home.directories = [
    ".config/yazi"
    ".local/state/yazi"
  ];
}
