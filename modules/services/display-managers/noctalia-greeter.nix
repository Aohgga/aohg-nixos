# 官方 services.displayManager.noctalia-greeter 模块的 dinit 版。
{
  lib,
  pkgs,
  config,
  ...
}:
let
  cfg = config.services.displayManager.noctalia-greeter;
  format = pkgs.formats.toml { };

  inherit (lib)
    all
    escapeShellArgs
    getExe'
    mkAfter
    mkDefault
    mkEnableOption
    mkIf
    mkOption
    mkPackageOption
    optionalAttrs
    ;
in
{
  options.services.displayManager.noctalia-greeter = {
    enable = mkEnableOption "Noctalia Greeter, a minimal login greeter for greetd";

    package = mkPackageOption pkgs "noctalia-greeter" { };

    extraArgs = mkOption {
      description = "Arguments to add to the noctalia-greeter-session invocation.";
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };

    passwordlessSyncUsers = mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Local users allowed to apply the constrained appearance-only sync through
        Polkit without authentication.
      '';
      example = [ "alice" ];
    };

    settings = mkOption {
      description = "Settings for noctalia-greeter written to greeter.toml.";
      inherit (format) type;
      default = { };
    };

    cursorTheme = {
      package = mkPackageOption pkgs "cursor theme" {
        nullable = true;
        default = null;
      };

      name = mkOption {
        type = lib.types.str;
        default = "Adwaita";
        description = "Name of the cursor theme to use for noctalia-greeter.";
      };
    };
  };

  config =
    let
      user = config.services.greetd.settings.default_session.user;
      group =
        let
          g = config.users.users.${user}.group or "";
        in
        if g != "" then g else "greeter";
    in
    mkIf cfg.enable {
      assertions = [
        {
          assertion = (config.users.users.${user} or { }) != { };
          message = "noctalia-greeter: user ${user} does not exist.";
        }
        {
          assertion = all (name: builtins.hasAttr name config.users.users) cfg.passwordlessSyncUsers;
          message = "noctalia-greeter: every passwordless sync user must be a configured user.";
        }
      ];

      services.displayManager.noctalia-greeter.settings.cursor = mkIf (cfg.cursorTheme.package != null) {
        theme = mkDefault cfg.cursorTheme.name;
        path = mkDefault "${cfg.cursorTheme.package}/share/icons";
      };

      environment.systemPackages = [ cfg.package ];

      systemd.tmpfiles.settings."10-noctalia-greeter" = {
        "/var/lib/noctalia-greeter".d = {
          inherit user group;
          mode = "0750";
        };
      }
      // optionalAttrs (cfg.settings != { }) {
        "/var/lib/noctalia-greeter/greeter.toml"."L+" = {
          argument = "${format.generate "greeter.toml" cfg.settings}";
          inherit user group;
          mode = "0644";
        };
      };

      services.greetd = {
        enable = mkDefault true;
        settings.default_session.command = mkDefault "${getExe' cfg.package "noctalia-greeter-session"} ${escapeShellArgs cfg.extraArgs}";
      };

      services.accounts-daemon.enable = mkDefault true;

      security.polkit = {
        enable = mkDefault true;
        enablePkexecWrapper = mkDefault true;
        extraConfig = mkIf (cfg.passwordlessSyncUsers != [ ]) (mkAfter ''
          polkit.addRule(function(action, subject) {
            var allowedUsers = ${builtins.toJSON cfg.passwordlessSyncUsers};
            var program = action.lookup("program");
            if (action.id == "org.noctalia.greeter.sync-appearance" &&
                program != null &&
                program.endsWith("/bin/noctalia-greeter-apply-appearance") &&
                action.lookup("user") == "root" &&
                subject.local && subject.active &&
                allowedUsers.indexOf(subject.user) >= 0) {
              return polkit.Result.YES;
            }
          });
        '');
      };
    };
}
