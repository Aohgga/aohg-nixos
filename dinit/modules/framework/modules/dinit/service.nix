# Shared schema for dinit services.
#
# Modules under modules/ write raw dinit-service(5) keys directly.  This schema
# is the declaration form for nixos/ and hosts/: a caller names intent
# (command, needs, wants, restart) and the module renders the dinit details
# (key names, restart policy, log default).  Raw keys still pass through, so a
# declaration can always drop to dinit-service(5) or use `extraConfig`.
{ lib }:
let
  inherit (lib) types;

  commandType = types.nullOr (types.either types.str types.path);

  serviceOptions = {
    enable = lib.mkOption {
      type = types.bool;
      default = true;
      description = ''
        Keep the service file but leave it out of boot.d when false, so it can
        still be started by hand (recovery shells, shutdown helpers).
      '';
    };

    type = lib.mkOption {
      type = types.enum [
        "process"
        "scripted"
        "internal"
        "triggered"
      ];
      default = "process";
      description = "`process` supervises a daemon, `scripted` runs a one-shot, `internal` starts nothing and only orders boot.";
    };

    command = lib.mkOption {
      type = commandType;
      default = null;
      description = "Program to run; required for `process` and `scripted`.";
    };

    restart = lib.mkOption {
      type = types.nullOr types.bool;
      default = null;
      description = "Whether dinit restarts the service after it exits.";
    };

    restartDelay = lib.mkOption {
      type = types.nullOr types.int;
      default = null;
      defaultText = "1 when restart is true";
      description = "Seconds between restarts.";
    };

    needs = lib.mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Hard dependencies (dinit `depends-on`): without them the service does not start.";
    };

    wants = lib.mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Soft dependencies (dinit `waits-for`): start them first when possible, never block on them.";
    };

    before = lib.mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Start this service before those (dinit `before`).";
    };

    after = lib.mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Start this service after those (dinit `after`).";
    };

    user = lib.mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Run as this user (dinit `run-as`).";
    };

    workingDir = lib.mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Working directory (dinit `working-dir`).";
    };

    envFile = lib.mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Environment file (dinit `env-file`).";
    };

    ready = lib.mkOption {
      type = types.nullOr (types.either types.int types.str);
      default = null;
      description = "Readiness notification (dinit `ready-notification`); an integer N means `pipefd:N`.";
    };

    stopCommand = lib.mkOption {
      type = commandType;
      default = null;
      description = "Command run to stop the service (dinit `stop-command`).";
    };

    smoothRecovery = lib.mkOption {
      type = types.bool;
      default = false;
      description = "Restart a daemon in place after a crash instead of bringing its dependents down.";
    };

    rlimitNofile = lib.mkOption {
      type = types.nullOr types.int;
      default = null;
      description = "RLIMIT_NOFILE for the service and everything it spawns.";
    };

    startTimeout = lib.mkOption {
      type = types.nullOr types.int;
      default = null;
      description = "Seconds allowed for startup.";
    };

    stopTimeout = lib.mkOption {
      type = types.nullOr types.int;
      default = null;
      description = "Seconds allowed for shutdown.";
    };

    logType = lib.mkOption {
      type = types.nullOr (
        types.enum [
          "buffer"
          "file"
          "none"
        ]
      );
      default = null;
      defaultText = "the logfile when one is set, otherwise the in-memory buffer";
      description = "Where the service's output goes.";
    };

    logfile = lib.mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Log file; implies `logType = \"file\"`.";
    };

    waitsForDir = lib.mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Directory of additional `waits-for` links (dinit `waits-for.d`).";
    };

    options = lib.mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "dinit service options (dinit `options`).";
    };

    extraConfig = lib.mkOption {
      type = types.attrsOf types.anything;
      default = { };
      description = "Raw dinit-service(5) settings merged last, for keys this schema does not name.";
    };
  };

  schemaNames = [
    "enable"
    "type"
    "command"
    "restart"
    "restartDelay"
    "needs"
    "wants"
    "before"
    "after"
    "user"
    "workingDir"
    "envFile"
    "ready"
    "stopCommand"
    "smoothRecovery"
    "rlimitNofile"
    "startTimeout"
    "stopTimeout"
    "logType"
    "logfile"
    "waitsForDir"
    "options"
    "extraConfig"
  ];

  submodule = types.submodule {
    freeformType = types.attrsOf types.anything;
    options = serviceOptions;
  };

  toAttrs =
    s:
    let
      restart = s.restart or null;
      ready =
        if (s.ready or null) == null then
          null
        else if builtins.isInt s.ready then
          "pipefd:${toString s.ready}"
        else
          s.ready;
      # raw dinit keys a module or declaration wrote directly
      native = lib.filterAttrs (n: _: !(builtins.elem n schemaNames)) s;
    in
    {
      inherit (s) type;
      # render skips this; boot.d uses it
      inherit (s) enable;
    }
    // lib.optionalAttrs (s.command or null != null) { inherit (s) command; }
    // lib.optionalAttrs (restart != null) { inherit restart; }
    # a one-shot never restarts; say so instead of making every caller spell it
    // lib.optionalAttrs (restart == null && s.type == "scripted") { restart = false; }
    // lib.optionalAttrs (s.restartDelay or null != null) { "restart-delay" = s.restartDelay; }
    // lib.optionalAttrs (s.restartDelay or null == null && restart == true) { "restart-delay" = 1; }
    // lib.optionalAttrs (s.needs or [ ] != [ ]) { "depends-on" = s.needs; }
    // lib.optionalAttrs (s.wants or [ ] != [ ]) { "waits-for" = s.wants; }
    // lib.optionalAttrs (s.before or [ ] != [ ]) { inherit (s) before; }
    // lib.optionalAttrs (s.after or [ ] != [ ]) { inherit (s) after; }
    // lib.optionalAttrs (s.user or null != null) { "run-as" = s.user; }
    // lib.optionalAttrs (s.workingDir or null != null) { "working-dir" = s.workingDir; }
    // lib.optionalAttrs (s.envFile or null != null) { "env-file" = s.envFile; }
    // lib.optionalAttrs (ready != null) { "ready-notification" = ready; }
    // lib.optionalAttrs (s.stopCommand or null != null) { "stop-command" = s.stopCommand; }
    // lib.optionalAttrs (s.smoothRecovery or false) { "smooth-recovery" = true; }
    // lib.optionalAttrs (s.rlimitNofile or null != null) { "rlimit-nofile" = s.rlimitNofile; }
    // lib.optionalAttrs (s.startTimeout or null != null) { "start-timeout" = s.startTimeout; }
    // lib.optionalAttrs (s.stopTimeout or null != null) { "stop-timeout" = s.stopTimeout; }
    // lib.optionalAttrs (s.logType or null != null) { "log-type" = s.logType; }
    // lib.optionalAttrs ((s.logType or null) == null && (s.command or null) != null) {
      "log-type" = if (s.logfile or null) != null then "file" else "buffer";
    }
    // lib.optionalAttrs (s.logfile or null != null) { inherit (s) logfile; }
    // lib.optionalAttrs (s.waitsForDir or null != null) { "waits-for.d" = s.waitsForDir; }
    // lib.optionalAttrs (s.options or null != null) { inherit (s) options; }
    // (s.extraConfig or { })
    // native;
in
{
  inherit submodule toAttrs;
}
