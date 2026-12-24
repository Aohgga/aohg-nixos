# 官方 security.polkit 模块的 dinit 版。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.security.polkit;
  iniFmt = pkgs.formats.ini { };
in
{
  options.security.polkit = {
    enable = lib.mkEnableOption "polkit";

    enablePkexecWrapper = lib.mkEnableOption "the setuid pkexec wrapper";

    package = lib.mkPackageOption pkgs "polkit" { };

    settings = lib.mkOption {
      description = ''
        Options for polkitd.
        See {manpage}`polkitd.conf(5)` for available options.
      '';
      type = lib.types.submodule {
        freeformType = iniFmt.type;
        options.Polkitd.ExpirationSeconds = lib.mkOption {
          description = "Expiration timeout of authenticated sessions.";
          type = lib.types.ints.positive;
          default = 300;
        };
      };
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "--no-debug"
        "--log-level=notice"
      ];
      description = "List of arguments to pass to the polkitd executable.";
    };

    extraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Any polkit rules to be added to config (in JavaScript).";
    };

    adminIdentities = lib.mkOption {
      type = with lib.types; listOf str;
      default = [ "unix-group:wheel" ];
      example = [
        "unix-user:alice"
        "unix-group:admin"
      ];
      description = ''
        Specifies which users are considered “administrators”, for those
        actions that require the user to authenticate as an
        administrator.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    security.polkit.package = lib.mkIf config.services.logind.enable (
      pkgs.polkit.override { useSystemd = false; }
    );

    environment.systemPackages = [
      cfg.package.bin
      cfg.package.out
    ];

    services.dbus.packages = [ cfg.package.out ];

    environment.pathsToLink = [ "/share/polkit-1" ];

    environment.etc."polkit-1/rules.d/10-nixos.rules".text = ''
      polkit.addAdminRule(function(action, subject) {
        return [${lib.concatStringsSep ", " (map (i: "\"${i}\"") cfg.adminIdentities)}];
      });

      ${cfg.extraConfig}
    '';

    environment.etc."polkit-1/polkitd.conf".source =
      iniFmt.generate "polkitd.conf" cfg.settings;

    security.pam.services.polkit-1 = {
      text = ''
        # Account management.
        account required pam_unix.so # unix (order 10900)

        # Authentication management.
        auth sufficient pam_unix.so likeauth try_first_pass # unix (order 11600)
        auth required pam_deny.so # deny (order 12400)

        # Password management.
        password sufficient pam_unix.so nullok yescrypt # unix (order 10200)

        # Session management.
        session required pam_env.so conffile=/etc/security/pam_env.conf readenv=0 # env (order 10100)
        session required pam_unix.so # unix (order 10200)
        session required pam_limits.so # limits (order 12200)
      '';
    };

    security.wrappers.pkexec = {
      enable = cfg.enablePkexecWrapper;
      setuid = true;
      owner = "root";
      group = "root";
      source = lib.getExe' cfg.package "pkexec";
    };

    security.wrappers.polkit-agent-helper-1 = {
      setuid = true;
      owner = "root";
      group = "root";
      source = "${cfg.package.out}/lib/polkit-1/polkit-agent-helper-1";
    };

    users.users.polkituser = {
      description = "PolKit daemon";
      uid = config.ids.uids.polkituser;
      group = "polkituser";
    };

    users.groups.polkituser = { };
  };
}
