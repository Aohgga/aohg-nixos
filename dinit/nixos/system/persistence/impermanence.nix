# dinit 系统用的精简版 impermanence。
#
# 主机把要逃过 btrfs-wipe 的目录/文件列在 `aohg.persistence.{system,home}`
# 下。它们从 /persistent（系统）或 /persist-home（home）bind mount 过来，
# 源目录由 tmpfiles 创建。路径相对于 /，例如 "/var/lib/bluetooth" 或
# ".config/lact"（home）。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.persistence;

  user = config.users.users.aohg;
  home = user.home;

  mkBind = source: target: {
    device = source;
    fsType = "none";
    options = [ "bind" ];
    neededForBoot = true;
  };

  systemRoot = cfg.system.root;
  homeRoot = cfg.home.root;

  systemDirs = map (p: { path = p; }) (lib.unique cfg.system.directories);
  homeDirs = map (
    p:
    if builtins.isString p then
      { path = p; mode = "0755"; }
    else
      { path = p.directory; mode = p.mode; }
  ) (lib.unique cfg.home.directories);
  homeFiles = map (p: { path = p; }) (lib.unique cfg.home.files);

  systemBinds = map (e: mkBind (systemRoot + e.path) e.path) systemDirs;
  homeBinds = map (e: mkBind (homeRoot + "/" + e.path) (home + "/" + e.path)) homeDirs;

  srcDirRules = map (e: "d ${systemRoot}${e.path} 0755 root root -") systemDirs
    ++ map (e: "d ${homeRoot}/${e.path} ${e.mode} ${user.name} users -") homeDirs
    ++ map (e: "f ${homeRoot}/${e.path} 0644 ${user.name} users -") homeFiles;
  # 目标目录由 initrd 的 bind 挂载预先创建（见 dinit/initrd.nix），这里只
  # 调整属主/权限：用 `z` 而不是 `d`，否则会和各模块自己的 `d` 规则重复，
  # tmpfiles 每次启动都报 "Duplicate line"。
  targetRules = map (e: "z ${e.path} 0755 root root -") systemDirs
    ++ map (e: "z ${home}/${e.path} ${e.mode} ${user.name} users -") homeDirs;

  # home.files 走 fileSystems 的 bind 挂载（initrd 阶段处理），不再生成
  # tmpfiles 的 L+ 规则——目标已是挂载点，L+ 会报 EBUSY。

  rule = e: "d ${homeRoot}/${e.path} 0755 ${user.name} users -";
in
{
  options.aohg.persistence = {
    system.directories = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "持久化到 /persistent 的绝对系统路径。";
    };
    system.files = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "持久化到 /persistent 的绝对系统文件。";
    };
    system.root = lib.mkOption {
      type = lib.types.str;
      default = "/persistent";
      description = "系统路径的存储位置。";
    };
    home.root = lib.mkOption {
      type = lib.types.str;
      default = "/persist-home";
      description = "home 路径的存储位置。";
    };
    home.directories = lib.mkOption {
      type = lib.types.listOf (
        lib.types.either lib.types.str (lib.types.submodule {
          options = {
            directory = lib.mkOption { type = lib.types.str; };
            mode = lib.mkOption {
              type = lib.types.str;
              default = "0700";
            };
          };
        })
      );
      default = [ ];
      description = "持久化到 /persist-home 的相对 home 目录（可带 mode）。";
    };
    home.files = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "持久化到 /persist-home 的相对 home 文件。";
    };
  };

  config = {
    fileSystems = lib.mkMerge [
      (lib.listToAttrs (map (e: lib.nameValuePair e.path (mkBind (systemRoot + e.path) e.path)) systemDirs))
      (lib.listToAttrs (map (e: lib.nameValuePair (home + "/" + e.path) (mkBind (homeRoot + "/" + e.path) (home + "/" + e.path))) (homeDirs ++ homeFiles)))
    ];

    # File binds need their type known before the source exists; otherwise the
    # initrd's generic bind handler creates a directory for e.g. .gitconfig.
    dinit.initrd.bindFiles = map (e: home + "/" + e.path) homeFiles;

    dinit.tmpfiles.rules = srcDirRules ++ targetRules;
  };
}
