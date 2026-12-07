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

  systemDirs = map (p: { path = p; }) cfg.system.directories;
  homeDirs = map (p: { path = p; }) cfg.home.directories;
  homeFiles = map (p: { path = p; }) cfg.home.files;

  systemBinds = map (e: mkBind (systemRoot + e.path) e.path) systemDirs;
  homeBinds =
    map (e: mkBind (homeRoot + "/" + e.path) (home + "/" + e.path)) (homeDirs ++ homeFiles);

  srcDirRules = map (e: "d ${systemRoot}${e.path} 0755 root root -") systemDirs
    ++ map (e: "d ${homeRoot}/${e.path} 0755 ${user.name} users -") homeDirs
    ++ map (e: "f ${homeRoot}/${e.path} 0644 ${user.name} users -") homeFiles;
  targetRules = map (e: "d ${e.path} 0755 root root -") systemDirs
    ++ map (e: "d ${home}/${e.path} 0755 ${user.name} users -") homeDirs
    ++ map (e: "f ${home}/${e.path} 0644 ${user.name} users -") homeFiles;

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
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "持久化到 /persist-home 的相对 home 目录。";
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

    dinit.tmpfiles.rules = srcDirRules ++ targetRules;
  };
}
