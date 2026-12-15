# 本地 home 配置模块：部署用户 home 文件。
#
# 对外接口：
#   aohg.home.files."<相对 home 路径>" = { text | source; mode; };          # 主用户
#   aohg.home.xdg.{config,data,state,cache}.files."<相对 XDG 路径>" = {...};
#   programs.umbriel.settings = { ... };  # 主用户 umbriel 配置，见 local/desktop/umbriel-settings.nix
#
# 多用户或内部实现使用 aohg.home.users.<user>.*；主用户配置不直接写这个内部路径。
#
# 部署由 dinit 任务 home-activate-<user> 完成：启动时把清单里的文件
# symlink 到 home（覆盖旧文件），属主为用户。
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
        # lines（而不是 nullOr lines）以便支持 lib.mkAfter/mkBefore 合并，
        # 多个模块可以向同一个文件追加内容。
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
      cache.files = lib.mkOption { type = lib.types.attrsOf fileType; default = { }; };
      config.files = lib.mkOption { type = lib.types.attrsOf fileType; default = { }; };
      data.files = lib.mkOption { type = lib.types.attrsOf fileType; default = { }; };
      state.files = lib.mkOption { type = lib.types.attrsOf fileType; default = { }; };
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
        description = "Per-user internal Umbriel settings rendered to ~/.config/umbriel/config.toml; configuration normally uses programs.umbriel.settings.";
      };
    };
  };

  fileSource = path: file:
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

  userFiles = u:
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

  primaryName = config.aohg.user.name;
  internalPrimary = cfg.users.${primaryName} or { };
  xdgNonEmpty = xdg:
    xdg.cache.files != { }
    || xdg.config.files != { }
    || xdg.data.files != { }
    || xdg.state.files != { };
  primaryPublic = lib.optionalAttrs (cfg.files != { }) { files = cfg.files; }
    // lib.optionalAttrs (xdgNonEmpty cfg.xdg) { xdg = cfg.xdg; };
  primaryData = lib.recursiveUpdate internalPrimary primaryPublic;
  allUsers = cfg.users // lib.optionalAttrs (primaryData != { }) {
    ${primaryName} = primaryData;
  };

  users = lib.mapAttrs (_: u: userFiles u) allUsers;

  activate = user: files: pkgs.writeShellScript "home-activate-${user}" ''
    set -eu
    home=${lib.escapeShellArg (config.users.users.${user}.home)}
    user=${lib.escapeShellArg config.users.users.${user}.name}
    group=${lib.escapeShellArg config.users.users.${user}.group}
    # 激活脚本以 root 运行，mkdir -p 会把中间目录建在 root 名下；用户实例
    # 的日志/依赖目录（~/.local/state/dinit、~/.config/dinit.d）在登录时
    # 必须属于用户，否则 dinit 打不开服务日志、dbus-setenv 等一列服务失败。
    install -d -m 0755 -o "$user" -g "$group" \
      "$home" "$home/.config" "$home/.local" "$home/.cache" "$home/.var" \
      "$home/.local/share" "$home/.local/state" "$home/.local/bin" \
      "$home/.local/lib" "$home/.local/state/dinit" "$home/.config/dinit.d"
    ${lib.concatStrings (lib.mapAttrsToList (path: file: ''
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
    '') files)}
  '';
in
{
  options.aohg.home = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Deploy the user home configuration.";
    };

    users = lib.mkOption {
      type = lib.types.attrsOf userType;
      default = { };
      description = "Per-user home file trees.";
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
  };

  config = lib.mkIf cfg.enable {
    # 同一路径既登记持久化（bind mount）又部署 home 链接时，链接会盖住
    # bind 目标或直接 EBUSY；在构建期就报出来，别等到开机后。
    assertions = lib.mapAttrsToList (user: u: {
      assertion =
        let
          deployed = builtins.attrNames (userFiles u);
          persistedFiles = config.aohg.persistence.home.files;
          persistedDirs = map (p: if builtins.isString p then p else p.directory)
            config.aohg.persistence.home.directories;
          persisted = persistedFiles ++ persistedDirs;
          conflicts = path:
            builtins.elem path persistedFiles
            || builtins.any (p: p == path || lib.hasPrefix "${path}/" p) persisted;
        in
        !(builtins.any conflicts deployed);
      message = "用户 ${user} 的 home 部署路径与 aohg.persistence.home.* 冲突：home 文件会挡住 bind mount 或直接 EBUSY";
    }) allUsers;

    dinit.tasks = lib.mapAttrs' (user: files: lib.nameValuePair "home-activate-${user}" {
      command = activate user files;
      # 不要加 before = [ "tmpfiles" ]：local-fs 依赖链上已经包含 tmpfiles
      # （udev-trigger），before 会构成环，dinit 报 "cyclic dependency" 后
      # boot 卡住。home.files 的 bind 在 initrd 完成，属主由 stage2 的
      # 持久化初始化和本任务共同修正。
      depends-on = [ "local-fs" ];
      "log-type" = "buffer";
    }) users;

  };
}
