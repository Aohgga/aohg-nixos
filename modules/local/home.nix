# 本地 home 配置模块（替代 hjem）。
#
# 对外接口：
#   aohg.home.users.<user>.files."<相对 home 路径>" = { text | source; mode; };
#   aohg.home.users.<user>.xdg.{config,data,state,cache}.files."<相对 XDG 路径>" = {...};
#   aohg.home.users.<user>.programs.umbriel.settings = { ... };  # 渲染到 ~/.config/umbriel/config.toml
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

  userType = lib.types.submodule {
    options = {
      files = lib.mkOption {
        type = lib.types.attrsOf fileType;
        default = { };
        description = "Files relative to the home directory.";
      };
      xdg.cache.files = lib.mkOption { type = lib.types.attrsOf fileType; default = { }; };
      xdg.config.files = lib.mkOption { type = lib.types.attrsOf fileType; default = { }; };
      xdg.data.files = lib.mkOption { type = lib.types.attrsOf fileType; default = { }; };
      xdg.state.files = lib.mkOption { type = lib.types.attrsOf fileType; default = { }; };
      programs.umbriel.settings = lib.mkOption {
        type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
        default = null;
        description = "Umbriel settings rendered to ~/.config/umbriel/config.toml.";
      };
    };
  };

  fileSource = path: file:
    if file.source != null then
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

  users = lib.mapAttrs (_: u: userFiles u) cfg.users;

  activate = user: files: pkgs.writeShellScript "home-activate-${user}" ''
    set -eu
    home=${lib.escapeShellArg (config.users.users.${user}.home)}
    user=${lib.escapeShellArg config.users.users.${user}.name}
    group=${lib.escapeShellArg config.users.users.${user}.group}
    # 激活脚本以 root 运行，mkdir -p 会把中间目录建在 root 名下；用户实例
    # 的日志/依赖目录（~/.local/state/dinit、~/.config/dinit.d）在登录时
    # 必须属于用户，否则 dinit 打不开服务日志、dbus-setenv 等一列服务失败。
    install -d -m 0755 -o "$user" -g "$group" \
      "$home" "$home/.config" "$home/.local" "$home/.cache" \
      "$home/.local/state/dinit" "$home/.config/dinit.d"
    ${lib.concatStrings (lib.mapAttrsToList (path: file: ''
      target="$home/${path}"
      ${pkgs.coreutils}/bin/mkdir -p "$(dirname "$target")"
      ${pkgs.coreutils}/bin/chown ${config.users.users.${user}.name}:${config.users.users.${user}.group} "$(dirname "$target")" || true
      ${pkgs.coreutils}/bin/rm -f "$target"
      ${pkgs.coreutils}/bin/ln -s ${lib.escapeShellArg (toString (fileSource path file))} "$target"
      ${pkgs.coreutils}/bin/chown -h ${config.users.users.${user}.name}:${config.users.users.${user}.group} "$target" || true
    '') files)}
  '';
in
{
  options.aohg.home = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Deploy the user home configuration (replaces hjem).";
    };

    users = lib.mkOption {
      type = lib.types.attrsOf userType;
      default = { };
      description = "Per-user home file trees.";
    };
  };

  config = lib.mkIf cfg.enable {
    dinit.tasks = lib.mapAttrs' (user: files: lib.nameValuePair "home-activate-${user}" {
      command = activate user files;
      depends-on = [
        "local-fs"
        "tmpfiles"
      ];
      "log-type" = "buffer";
    }) users;
  };
}
