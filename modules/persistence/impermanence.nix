# 通用持久化声明：共享配置只写 aohg.persistence；由 dinit 实现。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.aohg.persistence;
  user = config.users.users.${config.users.users.aohg.name};
  home = user.home;
  uid = toString user.uid;
  gid = toString (config.users.groups.${user.group}.gid);
  userOwner = "${uid}:${gid}";

  mkBind =
    {
      source,
      target,
      allowTrash ? true,
    }:
    {
      device = source;
      fsType = "none";
      options = [
        "bind"
        "x-gvfs-hide"
      ]
      ++ lib.optional allowTrash "x-gvfs-trash";
      neededForBoot = true;
    };

  systemRoot = cfg.system.root;
  homeRoot = cfg.home.root;

  systemDirs = map (p: { path = p; }) (lib.unique cfg.system.directories);
  homeDirs = map (
    p:
    if builtins.isString p then
      {
        path = p;
        mode = "0755";
      }
    else
      {
        path = p.directory;
        mode = p.mode;
      }
  ) (lib.unique cfg.home.directories);
  homeDirPaths = map (e: e.path) homeDirs;
  homeFiles = map (p: { path = p.file; method = p.method; }) (lib.unique cfg.home.files);
  homeFilePaths = map (e: e.path) homeFiles;
  boundHomeFiles = lib.filter (e: e.method == "bind") homeFiles;
  symlinkHomeFiles = lib.filter (e: e.method == "symlink") homeFiles;

  # A persisted directory and any path below it cannot both be declared:
  # the child would be either redundant or, for a symlinked file, a
  # self-reference through the directory's bind mount.
  homePathAssertions = lib.concatMap (
    parent:
    lib.concatMap (
      child:
      lib.optional (child != parent && lib.hasPrefix "${parent}/" child) {
        assertion = false;
        message = "aohg.persistence.home: `${parent}` 已持久化，不能再持久化其子路径 `${child}`。";
      }
    ) (homeFilePaths ++ homeDirPaths)
  ) homeDirPaths;

  homeFileMethodConflicts = lib.concatMap (
    entries:
    lib.optional (lib.length entries > 1) {
      assertion = false;
      message = "aohg.persistence.home: 同一文件被多次持久化：`${(builtins.head entries).path}`。";
    }
  ) (lib.attrValues (lib.groupBy (e: e.path) homeFiles));

  systemBinds = map (e: {
    name = e.path;
    value = mkBind {
      source = systemRoot + e.path;
      target = e.path;
    };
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
    value = mkBind {
      source = homeRoot + "/" + e.path;
      target = home + "/" + e.path;
    };
  }) boundHomeFiles;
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
    "${pkgs.coreutils}/bin/install -d -m ${mode} -o ${uidSpec} -g ${gidSpec} ${lib.concatStringsSep " " (map lib.escapeShellArg paths)}\n";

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
  ) (lib.foldl' (acc: p: acc // { ${p} = "0755"; }) { } (homeDirParents ++ homeFileParents)) homeDirs;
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

  homeFileLinks = lib.concatMapStrings (e: let
      linkPath = home + "/" + e.path;
      sourcePath = homeRoot + "/" + e.path;
    in ''
      if [ -L ${lib.escapeShellArg linkPath} ] &&
         [ "$(readlink -f ${lib.escapeShellArg linkPath})" = ${lib.escapeShellArg sourcePath} ]; then
        :
      elif [ -e ${lib.escapeShellArg linkPath} ] || [ -L ${lib.escapeShellArg linkPath} ]; then
        echo "dinit-persistence: ${linkPath} already exists; skipping symlink" >/dev/console
      else
        ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname ${lib.escapeShellArg linkPath})"
        ${pkgs.coreutils}/bin/ln -s ${lib.escapeShellArg sourcePath} ${lib.escapeShellArg linkPath}
        ${pkgs.coreutils}/bin/chown -h ${userOwner} ${lib.escapeShellArg linkPath} 2>/dev/null || true
      fi
    '') symlinkHomeFiles;

  persistenceSetup = pkgs.writeShellScript "dinit-persistence-setup" ''
    set -eu
    export PATH=${lib.makeBinPath [ pkgs.coreutils ]}

    ${installDirs "0" "0" "0755" ([ systemRoot ] ++ systemSourcePaths)}
    ${pkgs.coreutils}/bin/mkdir -p -- ${lib.concatStringsSep " " (map lib.escapeShellArg systemTargetParents)}
    ${installDirs "0" "0" "0755" systemTargetPaths}

    ${pkgs.coreutils}/bin/mkdir -p -- ${lib.escapeShellArg (parentDir homeRoot)}
    ${installDirs uid gid "0700" [
      homeRoot
      (homeRoot + "/.Trash-${uid}")
    ]}
    ${installDirs uid gid "0755" [ home ]}
    ${homeDirsByMode}
    ${homeFileSetup}
    ${homeFileLinks}
  '';

  dinitConfig = {
    fileSystems = lib.mkMerge [
      (lib.listToAttrs systemBinds)
      (lib.listToAttrs (homeBinds ++ homeFileBinds))
    ];

    # File bind mounts need their type known before the source exists;
    # otherwise the initrd's generic bind handler creates a directory for e.g.
    # .gitconfig.  Symlinked files are created in persistenceSetup below.
    dinit.initrd.bindFiles = map (e: home + "/" + e.path) boundHomeFiles;

    assertions = homePathAssertions ++ homeFileMethodConflicts;

    # Create persistent sources, target parents and file symlinks before
    # dinit/tmpfiles run, matching nix-community/impermanence's
    # activation-time directory setup.
    dinit.stage2PreActivation = ''
      if ! ${persistenceSetup} >/run/persistence-setup.log 2>&1; then
        ${pkgs.coreutils}/bin/touch /run/boot/persistence-setup.failed
        echo "dinit-stage2: persistence setup failed (see /run/persistence-setup.log)" > /dev/console
      fi
    '';
  };
in
{
  imports = [ ./options.nix ];

  config = dinitConfig;
}
