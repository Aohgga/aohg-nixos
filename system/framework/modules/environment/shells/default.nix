{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
let
  atom = lib.types.oneOf [
    lib.types.int
    lib.types.str
    lib.types.path
  ];

  toStr = v: if lib.isPath v then "${v}" else toString v;

  sessionVarsScript = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (name: value: "export ${name}=${lib.escapeShellArg value}") (
      lib.filterAttrs (_: value: value != null) config.environment.variables
    )
  );

  setEnvironmentVars = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (name: value: "export ${name}=${lib.escapeShellArg value}") (
      lib.filterAttrs (_: value: value != null) (
        config.environment.variables // config.environment.sessionVariables
      )
    )
  );

  profileRelativeVars = lib.flip lib.mapAttrs config.environment.profileRelativeSessionVariables (
    envVar: suffixes:
    lib.concatMap (profile: map (suffix: "${profile}${suffix}") suffixes) config.environment.profiles
  );
in
{
  options.environment.shells = lib.mkOption {
    type = with lib.types; listOf (either shellPackage path);
    default = [ ];
  };

  options.environment.shellAliases = lib.mkOption {
    type = with lib.types; attrsOf (nullOr (either str path));
    default = { };
    description = "Aliases added to all users' shells.";
  };

  options.environment.shellInit = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Shell script code called during shell initialization.";
  };

  options.environment.loginShellInit = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Shell script code called during login shell initialization.";
  };

  options.environment.interactiveShellInit = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Shell script code called during interactive shell initialization.";
  };

  options.environment.variables = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.nullOr (lib.types.coercedTo atom lib.singleton (lib.types.listOf atom))
    );
    default = { };
    apply = lib.mapAttrs (
      _: value: if value == null then null else lib.concatMapStringsSep ":" toStr value
    );
    description = ''
      Environment variables to set for POSIX-compliant login shells (bash, zsh,
      dash, ...) via {file}`/etc/profile.d/`. Shells with non-POSIX syntax,
      such as `fish`, do not source these scripts and will not pick up these
      variables.

      The value of each variable can be a string, a path, an integer, or a
      list of those, in which case the list is joined with `:`.

      Setting a variable to `null` does not set anything on its own, but lets
      you override a value set by another module to effectively cancel it out.
    '';
    example = {
      EDITOR = "nvim";
      XDG_DATA_DIRS = [
        "/usr/share"
        "/usr/local/share"
      ];
    };
  };

  options.environment.sessionVariables = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.nullOr (lib.types.coercedTo atom lib.singleton (lib.types.listOf atom))
    );
    default = { };
    apply = lib.mapAttrs (
      _: value: if value == null then null else lib.concatMapStringsSep ":" toStr value
    );
    description = ''
      Environment variables applied to the whole user session through pam_env.
      Values are strings or lists of strings joined with `:`.
    '';
  };

  options.environment.profiles = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [
      "/nix/var/nix/profiles/default"
      "/run/current-system/sw"
    ];
    description = "Profiles used to build the global environment.";
  };

  options.environment.profileRelativeSessionVariables = lib.mkOption {
    type = lib.types.attrsOf (lib.types.listOf lib.types.str);
    default = { };
    description = "Session variables assembled from environment.profiles and relative paths.";
  };

  config = {
    environment.variables = lib.mkMerge [
      (lib.mapAttrs (name: value: lib.mkDefault value) (
        lib.filterAttrs (_: value: value != [ ]) profileRelativeVars
      ))
    ];

    environment.sessionVariables = lib.mkMerge [
      (lib.mapAttrs (name: value: lib.mkDefault value) (
        lib.filterAttrs (_: value: value != [ ]) profileRelativeVars
      ))
    ];

    system.build.setEnvironment = pkgs.writeText "set-environment" ''
      # DO NOT EDIT -- this file has been generated automatically.
      export __NIXOS_SET_ENVIRONMENT_DONE=1
      ${setEnvironmentVars}
    '';

    environment.etc.shells.text = ''
      ${lib.concatStringsSep "\n" (map utils.toShellPath config.environment.shells)}
      /bin/sh
    '';

    environment.etc.profile.text = ''
      # /etc/profile: system-wide initialisation for POSIX login shells

      # Source the drop-in scripts.
      if [ -d /etc/profile.d ]; then
        for i in /etc/profile.d/*.sh; do
          [ -r "$i" ] && . "$i"
        done
        unset i
      fi
    '';

    environment.etc."profile.d/session-vars.sh" = lib.mkIf (config.environment.variables != { }) {
      text = sessionVarsScript;
    };

    # NixOS applies these to the whole user session through pam_env; the
    # framework only wired login shells, so a graphical session started by
    # greetd did not inherit any of them.
    security.pam.environment = lib.mapAttrs (_: v: {
      default = lib.mkDefault v;
    }) (lib.filterAttrs (_: v: v != null) (
      config.environment.variables // config.environment.sessionVariables
    ));
  };
}
