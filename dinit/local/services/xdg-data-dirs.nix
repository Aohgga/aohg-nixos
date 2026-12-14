# 把 XDG 用户目录链接到持久化数据盘（tmpfs home 的机器）。
{ config, lib, ... }:
let
  cfg = config.aohg.services.xdg-data-dirs;
  links = lib.concatMapStrings (d: "\"$home/${d}\" ") cfg.directories;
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

  config = lib.mkIf cfg.enable {
    dinit.tasks.xdg-data-dirs = {
      command = ''
        home=${cfg.home}
        for d in ${lib.concatStringsSep " " cfg.directories}; do
          rm -rf "$home/$d"
          ln -sfn ${cfg.dataDir}/"$d" "$home/$d"
        done
        rm -rf "$home/data"
        ln -sfn ${cfg.dataDir} "$home/data"
        mkdir -p "$home/.local/share"
        rm -rf "$home/.local/share/backgrounds"
        ln -sfn ${cfg.dataDir}/${cfg.wallpapers} "$home/.local/share/backgrounds"
        chown -h ${cfg.user}:${cfg.group} ${links}"$home/data" "$home/.local/share/backgrounds" || true
      '';
      depends-on = [ "local-fs" ];
    };
  };
}
