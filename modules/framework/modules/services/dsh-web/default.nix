# DeepSeek Harness 网页 UI（dsh-web）。
#
# 与 NixOS 模块一样：这里只提供 options 和 config，host/profile 负责启用
# 并传入包、端口、用户等。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.dsh-web;

  user = config.users.users.${cfg.user};
  home = user.home;
  dshHome = "${home}/.dsh";
  workspace = if cfg.workingDirectory != "" then cfg.workingDirectory else "${dshHome}/workspace";
in
{
  options.services.dsh-web = {
    enable = lib.mkEnableOption "DeepSeek Harness web service";

    package = lib.mkOption {
      type = lib.types.package;
      example = lib.literalExpression "pkgs.dsh.dsh";
      description = "Package providing `bin/dsh`.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "aohg";
      description = "User the service runs as.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "users";
      description = "Group owning the data directories.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address `dsh` listens on.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 3080;
      description = "Port `dsh` listens on.";
    };

    profile = lib.mkOption {
      type = lib.types.str;
      default = "nix-web";
      description = "`dsh --profile` to use.";
    };

    workingDirectory = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Working directory; defaults to `~/.dsh/workspace`.";
    };

    environment = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Extra environment variables for the service.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = builtins.hasAttr cfg.user config.users.users;
        message = "services.dsh-web: user '${cfg.user}' is not defined";
      }
    ];

    environment.etc."dsh/env".text =
      lib.concatStringsSep "\n" (
        [
          "HOME=${home}"
          "DSH_HOME=${dshHome}"
          "XDG_RUNTIME_DIR=/run/user/${toString user.uid}"
          "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/${toString user.uid}/bus"
          "PATH=/run/wrappers/bin:/run/current-system/sw/bin:/etc/profiles/per-user/${cfg.user}/bin"
        ]
        ++ lib.mapAttrsToList (k: v: "${k}=${v}") cfg.environment
      )
      + "\n";

    dinit.tmpfiles.rules = [
      "d ${dshHome} 0700 ${cfg.user} ${cfg.group} -"
      "d ${workspace} 0700 ${cfg.user} ${cfg.group} -"
    ];

    dinit.services.dsh-web = {
      type = "process";
      command = "${cfg.package}/bin/dsh --profile ${cfg.profile} --no-open --host ${cfg.host} --port ${toString cfg.port}";
      run-as = cfg.user;
      "working-dir" = workspace;
      "env-file" = "/etc/dsh/env";
      depends-on = [ "tmpfiles" ];
      waits-for = [ "local-fs" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
