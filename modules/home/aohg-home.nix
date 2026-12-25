# 共享的 aohg.home：声明用户 home 文件，由后端生成激活机制。
# systemd/dinit 只负责何时运行激活脚本；文件生成与冲突检查保持一致。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.aohg.home;

  fileType = lib.types.submodule {
    options = {
      text = lib.mkOption {
        type = lib.types.lines;
        default = "";
        description = "File contents (written to the store).";
      };
      source = lib.mkOption {
        type = lib.types.nullOr (lib.types.either lib.types.path lib.types.str);
        default = null;
        description = "Existing file to link.";
      };
      mode = lib.mkOption {
        type = lib.types.str;
        default = "0444";
        description = "Permissions of the linked file.";
      };
    };
  };

  xdgType = lib.types.submodule {
    options = {
      cache.files = lib.mkOption {
        type = lib.types.attrsOf fileType;
        default = { };
      };
      config.files = lib.mkOption {
        type = lib.types.attrsOf fileType;
        default = { };
      };
      data.files = lib.mkOption {
        type = lib.types.attrsOf fileType;
        default = { };
      };
      state.files = lib.mkOption {
        type = lib.types.attrsOf fileType;
        default = { };
      };
    };
  };

  userType = lib.types.submodule {
    options = {
      files = lib.mkOption {
        type = lib.types.attrsOf fileType;
        default = { };
        description = "Files relative to the home directory.";
      };
      xdg = lib.mkOption {
        type = xdgType;
        default = { };
        description = "XDG files relative to the home directory.";
      };
      programs.umbriel.settings = lib.mkOption {
        type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
        default = null;
        description = "Per-user internal Umbriel settings rendered to ~/.config/umbriel/config.toml.";
      };
    };
  };

  fileSource =
    path: file:
    if file.source != null then
      if builtins.isPath file.source then
        builtins.path {
          path = file.source;
          name = "home-${lib.replaceStrings [ "/" ] [ "-" ] path}";
        }
      else
        file.source
    else
      pkgs.writeText "home-${lib.replaceStrings [ "/" ] [ "-" ] path}" file.text;

  prefix = p: lib.mapAttrs' (name: value: lib.nameValuePair "${p}/${name}" value);

  userFiles =
    u:
    (prefix ".cache" u.xdg.cache.files)
    // (prefix ".config" u.xdg.config.files)
    // (prefix ".local/share" u.xdg.data.files)
    // (prefix ".local/state" u.xdg.state.files)
    // u.files
    // lib.optionalAttrs (u.programs.umbriel.settings != null) {
      ".config/umbriel/config.toml" = {
        source = (pkgs.formats.toml { }).generate "umbriel-config.toml" u.programs.umbriel.settings;
      };
    };

  primaryName = cfg.primaryUser;
  internalPrimary = if primaryName == null then { } else cfg.users.${primaryName} or { };
  xdgNonEmpty =
    xdg:
    xdg.cache.files != { }
    || xdg.config.files != { }
    || xdg.data.files != { }
    || xdg.state.files != { };
  primaryPublic =
    lib.optionalAttrs (cfg.files != { }) { files = cfg.files; }
    // lib.optionalAttrs (xdgNonEmpty cfg.xdg) { xdg = cfg.xdg; };
  primaryData = lib.optionalAttrs (primaryName != null) (
    lib.recursiveUpdate internalPrimary primaryPublic
  );
  allUsers =
    cfg.users
    // lib.optionalAttrs (primaryData != { }) {
      ${primaryName} = primaryData;
    };
  excluded =
    path:
    builtins.any (
      prefix: path == prefix || lib.hasPrefix "${prefix}/" path
    ) cfg.excludePaths;
  users = lib.mapAttrs (_: u: lib.filterAttrs (path: _: !(excluded path)) (userFiles u)) allUsers;

  activate =
    user: files:
    pkgs.writeShellScript "home-activate-${user}" ''
      set -eu
      home=${lib.escapeShellArg (config.users.users.${user}.home)}
      user=${lib.escapeShellArg config.users.users.${user}.name}
      group=${lib.escapeShellArg config.users.users.${user}.group}
      # 日志/依赖目录必须在登录前归用户，否则用户实例服务会失败。
      install -d -m 0755 -o "$user" -g "$group" \
        "$home" "$home/.config" "$home/.local" "$home/.cache" "$home/.var" \
        "$home/.local/share" "$home/.local/state" "$home/.local/bin" \
        "$home/.local/lib" "$home/.local/state/dinit" "$home/.config/dinit.d"
      ${lib.concatStrings (
        lib.mapAttrsToList (path: file: ''
          target="$home"/${lib.escapeShellArg path}
          ${pkgs.coreutils}/bin/mkdir -p "$(dirname "$target")"
          ${pkgs.coreutils}/bin/chown "$user:$group" "$(dirname "$target")" || true
          if [ -d "$target" ] && [ ! -L "$target" ]; then
            ${pkgs.coreutils}/bin/rm -rf -- "$target"
          else
            ${pkgs.coreutils}/bin/rm -f -- "$target"
          fi
          ${pkgs.coreutils}/bin/ln -s ${lib.escapeShellArg (toString (fileSource path file))} "$target"
          ${pkgs.coreutils}/bin/chown -h "$user:$group" "$target" || true
        '') files
      )}
    '';
in
{
  options.aohg.home = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Deploy the user home configuration.";
    };

    primaryUser = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "使用顶层 files/xdg 的主用户名；由 init 后端或显式配置设置。";
    };

    users = lib.mkOption {
      type = lib.types.attrsOf userType;
      default = { };
      description = "Per-user home file trees.";
    };

    excludePaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "不部署的 home 路径前缀，例如 .local 或 .config/umbriel。";
    };

    files = lib.mkOption {
      type = lib.types.attrsOf fileType;
      default = { };
      description = "Files for the primary user relative to the home directory.";
    };

    xdg = lib.mkOption {
      type = xdgType;
      default = { };
      description = "XDG files for the primary user.";
    };

    activationScripts = lib.mkOption {
      type = lib.types.attrsOf lib.types.package;
      default = { };
      internal = true;
      description = "各用户 home 激活脚本，由 init 后端安装为服务/任务。";
    };
  };

  config = lib.mkMerge [
    {
      aohg.home.primaryUser = lib.mkDefault config.users.users.aohg.name;
    }
    (lib.mkIf cfg.enable {
      assertions = lib.mapAttrsToList (user: u: {
        assertion =
          let
            deployed = builtins.attrNames (userFiles u);
            persistedFiles = map (
              p: if builtins.isString p then p else p.file
            ) config.aohg.persistence.home.files;
            persistedDirs = map (
              p: if builtins.isString p then p else p.directory
            ) config.aohg.persistence.home.directories;
            persisted = persistedFiles ++ persistedDirs;
            conflicts =
              path:
              builtins.elem path persistedFiles
              || builtins.any (p: p == path || lib.hasPrefix "${path}/" p) persisted;
          in
          !(builtins.any conflicts deployed);
        message = "用户 ${user} 的 home 部署路径与 aohg.persistence.home.* 冲突：home 文件会挡住 bind mount 或直接 EBUSY";
      }) allUsers;

      aohg.home.activationScripts = lib.mapAttrs activate users;
    })
    (lib.mkIf cfg.enable {
      dinit.tasks = lib.mapAttrs' (
        user: script:
        lib.nameValuePair "home-activate-${user}" {
          command = script;
          # 不要加 before = [ "tmpfiles" ]：local-fs 依赖链已包含 tmpfiles。
          depends-on = [ "local-fs" ];
          "log-type" = "buffer";
        }
      ) cfg.activationScripts;
    })
  ];
}
