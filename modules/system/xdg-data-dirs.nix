# 通用 XDG 数据目录接口：dinit 用启动任务完成链接。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.aohg.services.xdg-data-dirs;
in
{
  options.aohg.services.xdg-data-dirs = {
    enable = lib.mkEnableOption "把 XDG 用户目录链接到数据盘";
    dataDir = lib.mkOption {
      type = lib.types.str;
      description = "数据盘挂载点；没有通用默认值，启用时必须声明。";
    };
    user = lib.mkOption {
      type = lib.types.str;
      description = "要链接 XDG 目录的用户；没有通用默认值，启用时必须声明。";
    };
    home = lib.mkOption {
      type = lib.types.str;
      default = "/home/${cfg.user}";
      defaultText = lib.literalExpression ''"/home/''${config.aohg.services.xdg-data-dirs.user}"'';
      description = "用户 home 目录。";
    };
    group = lib.mkOption {
      type = lib.types.str;
      default = "users";
      description = "链接和目标目录的组。";
    };
    directories = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "Documents"
        "Downloads"
        "Games"
        "Music"
        "Pictures"
        "Videos"
      ];
      description = "链接到数据盘的用户目录。";
    };
    wallpapers = lib.mkOption {
      type = lib.types.str;
      default = "wallpapers";
      description = "数据盘里的壁纸子目录，链接到 XDG backgrounds。";
    };
  };

  config =
    lib.mkIf cfg.enable {
      dinit.tasks.xdg-data-dirs = {
        command = pkgs.writeShellScript "xdg-data-dirs" ''
          set -eu
          home=${lib.escapeShellArg cfg.home}
          data_dir=${lib.escapeShellArg cfg.dataDir}
          owner=${lib.escapeShellArg "${cfg.user}:${cfg.group}"}
          link_dir() {
            target=$1
            source=$2
            if [ -L "$target" ]; then
              ${pkgs.coreutils}/bin/rm -f -- "$target"
            elif [ -e "$target" ]; then
              if [ -d "$target" ] && [ -z "$(${pkgs.coreutils}/bin/ls -A -- "$target")" ]; then
                ${pkgs.coreutils}/bin/rmdir -- "$target"
              else
                echo "xdg-data-dirs: 跳过已存在路径 $target" >&2
                return 0
              fi
            fi
            ${pkgs.coreutils}/bin/ln -sfn -- "$source" "$target"
            ${pkgs.coreutils}/bin/chown -h "$owner" "$target" || true
          }
          for d in ${lib.escapeShellArgs cfg.directories}; do
            link_dir "$home/$d" "$data_dir/$d"
          done
          link_dir "$home/data" "$data_dir"
          ${pkgs.coreutils}/bin/mkdir -p -- "$home/.local/share"
          link_dir "$home/.local/share/backgrounds" "$data_dir"/${lib.escapeShellArg cfg.wallpapers}
        '';
        depends-on = [ "local-fs" ];
      };
    };
}
