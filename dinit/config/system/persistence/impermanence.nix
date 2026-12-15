# dinit 系统用的精简版 impermanence。
#
# 主机把要逃过 btrfs-wipe 的目录/文件列在 `aohg.persistence.{system,home}`
# 下。它们从 /persistent（系统）或 /persist-home（home）bind mount 过来，
# 源目录和目标父目录由 stage 2 初始化脚本按官方 impermanence 的方式创建并
# 同步属主/权限（在 dinit 和 tmpfiles 启动之前）。路径相对于 /，例如
# "/var/lib/bluetooth" 或 ".config/lact"（home）。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.aohg.persistence;

  userName = config.aohg.user.name;
  user = config.users.users.${userName};
  home = user.home;
  uid = toString user.uid;
  gid = toString (config.users.groups.${user.group}.gid);
  userOwner = "${uid}:${gid}";

  mkBind = { source, target, allowTrash ? true }: {
    device = source;
    fsType = "none";
    options = [ "bind" "x-gvfs-hide" ] ++ lib.optional allowTrash "x-gvfs-trash";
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

  systemBinds = map (e: {
    name = e.path;
    value = mkBind { source = systemRoot + e.path; target = e.path; };
  }) systemDirs;
  homeBinds = map (e: {
    name = home + "/" + e.path;
    value = mkBind {
      source = homeRoot + "/" + e.path;
      target = home + "/" + e.path;
      allowTrash = true;
    };
  }) homeDirs;
  homeFileBinds = map (e: {
    name = home + "/" + e.path;
    value = mkBind { source = homeRoot + "/" + e.path; target = home + "/" + e.path; };
  }) homeFiles;

  parentPrefixes =
    root: rel:
    let
      parts = lib.splitString "/" (lib.removePrefix "/" rel);
      count = lib.length parts - 1;
    in
    lib.genList (i: root + "/" + lib.concatStringsSep "/" (lib.take (i + 1) parts)) count;

  parentDir =
    p:
    let
      parts = lib.splitString "/" p;
    in
    lib.concatStringsSep "/" (lib.init parts);

  installDirs =
    uidSpec: gidSpec: mode: paths:
    "${pkgs.coreutils}/bin/install -d -m ${mode} -o ${uidSpec} -g ${gidSpec} ${
      lib.concatStringsSep " " (map lib.escapeShellArg paths)
    }\n";

  systemSourcePaths = lib.unique (
    lib.concatMap (e: parentPrefixes systemRoot e.path ++ [ (systemRoot + e.path) ]) systemDirs
  );
  systemTargetPaths = map (e: e.path) systemDirs;
  systemTargetParents = lib.unique (map (e: parentDir e.path) systemDirs);

  homeDirParents = lib.concatMap (
    e: parentPrefixes homeRoot e.path ++ parentPrefixes home e.path
  ) homeDirs;
  homeFileParents = lib.concatMap (
    e: parentPrefixes homeRoot e.path ++ parentPrefixes home e.path
  ) homeFiles;
  homePathModes = lib.foldl' (
    acc: e:
    acc
    // {
      ${homeRoot + "/" + e.path} = e.mode;
      ${home + "/" + e.path} = e.mode;
    }
  ) (
    lib.foldl' (acc: p: acc // { ${p} = "0755"; }) { } (homeDirParents ++ homeFileParents)
  ) homeDirs;
  homeModes = [ "0755" ] ++ lib.filter (m: m != "0755") (lib.unique (lib.attrValues homePathModes));
  homeDirsByMode = lib.concatMapStrings (
    mode:
    let
      paths = lib.attrNames (lib.filterAttrs (_: m: m == mode) homePathModes);
    in
    installDirs uid gid mode paths
  ) homeModes;

  homeFileSetup = lib.concatMapStrings (e: ''
    source_file=${lib.escapeShellArg (homeRoot + "/" + e.path)}
    if [ ! -e "$source_file" ]; then
      ${pkgs.coreutils}/bin/touch "$source_file"
      ${pkgs.coreutils}/bin/chown ${userOwner} "$source_file"
      ${pkgs.coreutils}/bin/chmod 0644 "$source_file"
    else
      ${pkgs.coreutils}/bin/chown -h ${userOwner} "$source_file" 2>/dev/null || true
    fi
  '') homeFiles;

  persistenceSetup = pkgs.writeShellScript "dinit-persistence-setup" ''
    set -eu
    export PATH=${lib.makeBinPath [ pkgs.coreutils ]}

    ${installDirs "0" "0" "0755" ([ systemRoot ] ++ systemSourcePaths)}
    ${pkgs.coreutils}/bin/mkdir -p -- ${lib.concatStringsSep " " (map lib.escapeShellArg systemTargetParents)}
    ${installDirs "0" "0" "0755" systemTargetPaths}

    ${pkgs.coreutils}/bin/mkdir -p -- ${lib.escapeShellArg (parentDir homeRoot)}
    ${installDirs uid gid "0700" [ homeRoot (homeRoot + "/.Trash-${uid}") ]}
    ${installDirs uid gid "0755" [ home ]}
    ${homeDirsByMode}
    ${homeFileSetup}
  '';
in
{
  options.aohg.persistence = {
    system.directories = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "持久化到 /persistent 的绝对系统路径。";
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
      (lib.listToAttrs systemBinds)
      (lib.listToAttrs (homeBinds ++ homeFileBinds))
    ];

    # File binds need their type known before the source exists; otherwise the
    # initrd's generic bind handler creates a directory for e.g. .gitconfig.
    dinit.initrd.bindFiles = map (e: home + "/" + e.path) homeFiles;

    # Create persistent sources and target parents before dinit/tmpfiles run,
    # matching nix-community/impermanence's activation-time directory setup.
    dinit.stage2PreActivation = ''
      if ! ${persistenceSetup} >/run/persistence-setup.log 2>&1; then
        ${pkgs.coreutils}/bin/touch /run/boot/persistence-setup.failed
        echo "dinit-stage2: persistence setup failed (see /run/persistence-setup.log)" > /dev/console
      fi
    '';
  };
}
