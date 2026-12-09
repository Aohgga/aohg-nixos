{ config, lib, ... }:
let
  user = config.aohg.primaryUser.name;
  userAttrs = config.users.users.${user};
  cfg = config.aohg.persistence;
  homeRoot = cfg.homeRoot;
in
{
  options.aohg.persistence = {
    homeRoot = lib.mkOption {
      type = lib.types.str;
      default = if config.networking.hostName == "Mech" then "/persist-home" else "/persistent";
      description = "持久化根目录；应用模块用 aohg.persistence.home.* 登记自己的路径。";
    };

    home.directories = lib.mkOption {
      type = lib.types.listOf (lib.types.either lib.types.str (lib.types.submodule {
        options = {
          directory = lib.mkOption { type = lib.types.str; };
          mode = lib.mkOption { type = lib.types.str; default = "0700"; };
        };
      }));
      default = [ ];
      description = "主用户 home 下要持久化的目录。";
    };

    home.files = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "主用户 home 下要持久化的单文件（用 symlink）。";
    };

    system.directories = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "系统级持久化目录（挂在 /persistent）。";
    };
  };

  config = {
    environment.persistence = lib.mkMerge [
      {
        "/persistent" = {
          hideMounts = true;
          directories = cfg.system.directories;
        };
      }
      {
        "${homeRoot}" = {
          allowTrash = true;
          hideMounts = true;
          users.${user} = {
            directories = cfg.home.directories;
            files = map (file: {
              inherit file;
              method = "symlink";
            }) cfg.home.files;
          };
        };
      }
    ];

    # 目标文件不存在时应用写入会静默丢失；开机按清单补出空文件。
    # yazi 等不走 GIO 的应用会在挂载点顶层创建 .Trash-<uid>，持久化子卷根属于
    # nobody，需要预建并交给用户。
    systemd.tmpfiles.rules =
      [ "d ${homeRoot}/.Trash-${toString userAttrs.uid} 0700 ${user} users -" ]
      ++ map (file: "f ${homeRoot}${userAttrs.home}/${file} 0600 ${user} users -") cfg.home.files;
  };
}
