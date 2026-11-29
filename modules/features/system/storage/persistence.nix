{ inputs, den, ... }:
let
  # 没有应用模块认领的路径放在这里。新应用的持久化应注册在自己的模块里，
  # 不要加到这个列表。
  baseFiles = [
    {
      file = ".bash_history";
      method = "symlink";
    }
    {
      file = ".config/mimeapps.list";
      method = "symlink";
    }
    {
      file = ".local/share/recently-used.xbel";
      method = "symlink";
    }
  ];

  baseSystemDirectories = [ "/var/lib/systemd" ];

  baseDirectories = [
    ".config/aohg-nixos"
    ".config/environment.d"
    ".local/share/applications"
    "Desktop"
    "Projects"
    "Public"
    "Templates"
  ];
in
{
  flake-file.inputs.impermanence = {
    url = "github:nix-community/impermanence";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.persistence = {
    nixos = { config, lib, ... }:
      let
        cfg = config.local.persistence;
        userName = config.local.primaryUser.name;
        userHome = config.users.users.${userName}.home;
      in
      {
        options.local.persistence = {
          homeRoot = lib.mkOption {
            type = lib.types.str;
            default = "/persistent";
            description = "用户 home 的持久化根目录；主机可覆盖。";
          };

          home = {
            directories = lib.mkOption {
              type = lib.types.listOf (
                lib.types.either lib.types.str (
                  lib.types.submodule {
                    options = {
                      directory = lib.mkOption { type = lib.types.str; };
                      mode = lib.mkOption {
                        type = lib.types.str;
                        default = "0755";
                      };
                    };
                  }
                )
              );
              default = [ ];
              description = "nixos 模块注册的 home 持久化目录。";
            };
            files = lib.mkOption {
              type = lib.types.listOf (
                lib.types.submodule {
                  options = {
                    file = lib.mkOption { type = lib.types.str; };
                    method = lib.mkOption {
                      type = lib.types.enum [
                        "auto"
                        "symlink"
                      ];
                      default = "symlink";
                    };
                  };
                }
              );
              default = [ ];
              description = "nixos 模块注册的 home 持久化单文件。";
            };
          };

          system.directories = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "各模块注册的系统持久化目录。";
          };
        };

        config = {
          environment.persistence = lib.mkMerge [
            {
              "/persistent".directories = cfg.system.directories ++ baseSystemDirectories;
            }
            {
              "${cfg.homeRoot}" = {
                users.${userName} = {
                  directories = cfg.home.directories ++ baseDirectories;
                  files = cfg.home.files ++ baseFiles;
                };
              };
            }
          ];

          # 目标文件不存在时应用写入会静默丢失；开机先按清单补出空文件，
          # 新加的条目不用手动 touch。
          #
          # yazi 等不走 GIO 的应用会在文件所在挂载点顶层创建 .Trash-<uid>；
          # 持久化子卷根属于 nobody，需要预建并交给用户。
          systemd.tmpfiles.rules = [
            "d ${cfg.homeRoot}/.Trash-${toString config.users.users.${userName}.uid} 0700 ${userName} users -"
          ]
          ++ map (f: "f ${cfg.homeRoot}${userHome}/${f.file} 0600 ${userName} users -") (
            cfg.home.files ++ baseFiles
          );
        };
      };
  };
}
