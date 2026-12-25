# 共享持久化接口：以 dinit 的写法为准。
{ config, lib, ... }:
let
  userName = config.users.users.aohg.name;
in
{
  options.aohg.persistence = {
    system.root = lib.mkOption {
      type = lib.types.str;
      default = "/persistent";
      description = "系统路径持久化存储的根目录。";
    };
    system.directories = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "持久化的系统绝对路径。";
    };
    home.root = lib.mkOption {
      type = lib.types.str;
      default = "/persist-home/home/${userName}";
      description = "主用户 home 持久化存储目录。";
    };
    home.directories = lib.mkOption {
      type = lib.types.listOf (
        lib.types.either lib.types.str (
          lib.types.submodule {
            options = {
              directory = lib.mkOption { type = lib.types.str; };
              mode = lib.mkOption {
                type = lib.types.str;
                default = "0700";
              };
            };
          }
        )
      );
      default = [ ];
      description = "持久化的 home 相对目录（可带 mode）。";
    };
    home.files = lib.mkOption {
      type = lib.types.listOf (
        lib.types.coercedTo lib.types.str (f: { file = f; }) (
          lib.types.submodule {
            options = {
              file = lib.mkOption {
                type = lib.types.str;
                description = "持久化的 home 相对文件。";
              };
              method = lib.mkOption {
                type = lib.types.enum [ "bind" "symlink" ];
                default = "bind";
                description = "单文件持久化方式：bind mount 或 symlink。";
              };
            };
          }
        )
      );
      default = [ ];
      description = ''
        Persisted home-relative files.  An entry may be a path string or
        `{ file = "..."; method = "bind" | "symlink"; }`; strings default to
        `bind`.  A persisted directory and a path below it may not both be
        declared.
      '';
    };
    btrfs.wipe = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            device = lib.mkOption { type = lib.types.str; };
            mountDir = lib.mkOption { type = lib.types.str; };
            subvolume = lib.mkOption { type = lib.types.str; };
            oldDir = lib.mkOption { type = lib.types.str; };
          };
        }
      );
      default = [ ];
      description = "挂载 root 前要重置的 btrfs 子卷（按主机声明）。";
    };
  };
}
