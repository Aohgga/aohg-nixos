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

  dshStart = pkgs.writeShellScript "dsh-web-start" ''
    export HOME=${lib.escapeShellArg home}
    export DSH_HOME=${lib.escapeShellArg dshHome}
    # tmpfiles only runs at boot; a first nrs switch can activate this service
    # before the profile workspace exists. Create it here as a self-healing path.
    ${pkgs.coreutils}/bin/install -d -m 0700 "$DSH_HOME" ${lib.escapeShellArg workspace}
    cd ${lib.escapeShellArg workspace}
    # The package's dsh wrapper seeds the managed profile on first invocation.
    exec ${cfg.package}/bin/dsh --profile ${cfg.profile} --no-open --host ${cfg.host} --port ${toString cfg.port}
  '';
in
{
  options.services.dsh-web = {
    enable = lib.mkEnableOption "DeepSeek Harness web service";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.dsh;
      defaultText = lib.literalExpression "pkgs.dsh";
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

    dinit-health.enable = lib.mkEnableOption "dinit health check for dsh-web";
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

    # DSH 长会话会撞上 Node 默认约 1.5 GiB 的堆上限；cgroup 上限是 4 GiB。
    services.dsh-web.environment.NODE_OPTIONS = lib.mkDefault "--max-old-space-size=2560";

    dinit.tmpfiles.rules = [
      "d ${dshHome} 0700 ${cfg.user} ${cfg.group} -"
      "d ${workspace} 0700 ${cfg.user} ${cfg.group} -"
    ];

    services.dinit-health.services = lib.mkIf cfg.dinit-health.enable [ "dsh-web" ];

    dinit.services.dsh-web = {
      type = "process";
      command = "${dshStart}";
      run-as = cfg.user;
      "working-dir" = home;
      "env-file" = "/etc/dsh/env";
      depends-on = [ "tmpfiles" ];
      waits-for = [
        "local-fs"
      ]
      ++ lib.optionals (config.dinit.services ? NetworkManager) [ "NetworkManager" ]
      ++ lib.optionals (config.dinit.services ? mihomo) [ "mihomo" ];
      restart = true;
      "restart-delay" = 1;
      options = "no-new-privs";
      "log-type" = "buffer";
    };
  };
}
