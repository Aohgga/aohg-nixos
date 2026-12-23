# Per-user dinit instances and the desktop session stack.
#
# the framework's user-session story mirrors Chimera: turnstiled is the session/login
# tracker and its dinit backend spawns a `dinit --user` instance when a PAM
# session is opened.  Compositors can provide dinit user services and pick up
# the running user manager automatically.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.dinit;
  turnstile = cfg.turnstile;

  render =
    attrs:
    lib.concatStrings (
      lib.mapAttrsToList (
        k: v:
        if k == "enable" || k == "boot" then
          ""
        else if lib.isList v then
          lib.concatMapStrings (x: "${k}: ${toString x}\n") v
        else
          "${k} = ${if lib.isBool v then (if v then "true" else "false") else toString v}\n"
      ) attrs
    );

  enabled = lib.filterAttrs (_: s: (s.enable or true) && (s.boot or true)) cfg.userServices;

  userServices = cfg.userServices // {
    boot = {
      type = "internal";
      "waits-for.d" = "/etc/dinit/user/boot.d";
    }
    // (cfg.userServices.boot or { });
  };

  # same persistent logging as the system manager, when configured
  stampUserLog =
    name: s:
    if cfg.userLogDir == null || s ? logfile || !(s ? command) then
      s
    else
      s
      // {
        log-type = "file";
        logfile = "${cfg.userLogDir}/${name}.log";
        logfile-permissions = "0644";
      };

  files = lib.mapAttrs (n: s: pkgs.writeText "dinit-user-${n}" (render s)) (
    lib.mapAttrs stampUserLog userServices
  );

  userDir = pkgs.runCommand "dinit-user-services" { } ''
    mkdir -p $out/boot.d
    ${lib.concatStrings (lib.mapAttrsToList (n: f: "cp ${f} $out/${n}\n") files)}
    ${lib.concatStrings (
      lib.mapAttrsToList (n: _: "ln -s ../${n} $out/boot.d/${n}\n") (lib.removeAttrs enabled [ "boot" ])
    )}
    find $out -type f -exec chmod 0644 {} +
    find $out -type d -exec chmod 0755 {} +
  '';

  sessionBusCommand = pkgs.writeShellScript "dinit-session-dbus" ''
    # PAM 一般会提供 XDG_RUNTIME_DIR；缺失时回退到 /run/user/<uid>，
    # 否则 dbus-daemon 会拿到 unix:path=/bus 而启动失败。
    export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    exec ${pkgs.dbus}/bin/dbus-daemon --session --nofork \
      --address="unix:path=$XDG_RUNTIME_DIR/bus" --print-address=4
  '';

  pipewireEnabled = (config.programs ? pipewire) && config.programs.pipewire.enable;

  pipewireServices = lib.optionalAttrs pipewireEnabled {
    pipewire = {
      type = "process";
      command = "${config.programs.pipewire.package}/bin/pipewire";
      # 与 wireplumber/pipewire-pulse 一样，等 dbus-setenv 设置好会话环境。
      depends-on = [ "dbus-setenv" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
      boot = false;
    };

    pipewire-pulse = {
      type = "process";
      command = "${config.programs.pipewire.package}/bin/pipewire-pulse";
      depends-on = [ "pipewire" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
      boot = false;
    };

    wireplumber = {
      type = "process";
      command = "${pkgs.wireplumber}/bin/wireplumber";
      depends-on = [ "pipewire" ];
      waits-for = [ "dbus-setenv" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
      boot = false;
    };
  };

  dbusSetenv = {
    dbus-setenv = {
      type = "scripted";
      # 会话启动时 dinit 用户实例的环境来自 PAM，没有图形变量；
      # 在这里统一设置（dinitctl setenv 影响之后启动的所有用户服务），
      # 并同步到 D-Bus 激活环境（portal、flatpak 应用都依赖它）。
      command = pkgs.writeShellScript "dinit-dbus-setenv" ''
        set -eu
        export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
        export WAYLAND_DISPLAY="''${WAYLAND_DISPLAY:-wayland-0}"
        export DISPLAY="''${DISPLAY:-:0}"
        export XDG_SESSION_TYPE="''${XDG_SESSION_TYPE:-wayland}"
        ${cfg.package}/bin/dinitctl --user setenv \
          DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
        ${cfg.package}/bin/dinitctl --user setenv WAYLAND_DISPLAY="$WAYLAND_DISPLAY"
        ${cfg.package}/bin/dinitctl --user setenv DISPLAY="$DISPLAY"
        ${cfg.package}/bin/dinitctl --user setenv XDG_SESSION_TYPE="$XDG_SESSION_TYPE"
        ${pkgs.dbus}/bin/dbus-update-activation-environment \
          DBUS_SESSION_BUS_ADDRESS WAYLAND_DISPLAY DISPLAY XDG_SESSION_TYPE XDG_RUNTIME_DIR \
          || true
      '';
      depends-on = [ "dbus" ];
      restart = false;
      "log-type" = "buffer";
    };
  };

  userDirsService = {
    user-dirs = {
      type = "scripted";
      command = pkgs.writeShellScript "dinit-user-dirs" ''
        home="''${HOME:-$(eval echo ~$(id -un))}"
        ${pkgs.coreutils}/bin/mkdir -p "$home/.config/dinit.d/boot.d"${
          lib.concatMapStrings (d: " \"$home/${d}\"") cfg.userDirs
        }
      '';
      restart = false;
      "log-type" = "buffer";
    };
  };

  sessionBus = {
    dbus = {
      type = "process";
      command = "${sessionBusCommand}";
      "ready-notification" = "pipefd:4";
      "smooth-recovery" = true;
      "log-type" = "file";
      logfile = "$HOME/.dbus-dinit.log";
    };
  };

  pamExec = "${pkgs.pam}/lib/security/pam_exec.so";

  # logind/polkit resolve a process to its session through the cgroup
  # hierarchy.  turnstiled spawns `dinit --user` from a root daemon, so the
  # whole desktop ends up in the root cgroup and polkit refuses to register
  # an agent ("Cannot determine session the caller is in").  This runs as
  # root from PAM right after pam_turnstile and grafts the manager's process
  # tree into the login session's cgroup.  It is a no-op when there is no
  # user manager to graft (greeter logins, root shells, ssh, ...).
  sessionCgroupHook = pkgs.writeShellScript "pam-session-cgroup" ''
    set -u
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.gnused
        pkgs.procps
      ]
    }

    [ "$(id -u)" = 0 ] || exit 0

    user=''${PAM_USER:-}
    [ -n "$user" ] || exit 0
    uid=$(id -u "$user" 2>/dev/null) || exit 0

    # the session cgroup is the one the PAM caller already sits in
    cg=$(sed -n 's/^0:://p' /proc/self/cgroup 2>/dev/null) || exit 0
    [ -n "$cg" ] && [ "$cg" != "/" ] || exit 0
    procs="/sys/fs/cgroup$cg/cgroup.procs"
    [ -w "$procs" ] || exit 0

    # pam_turnstile has asked turnstiled to spawn `dinit --user`
    managers=
    i=0
    while [ "$i" -lt 30 ]; do
      managers=$(pgrep -u "$uid" -x dinit 2>/dev/null | tr '\n' ' ')
      [ -n "$managers" ] && break
      i=$((i + 1))
      sleep 0.1
    done
    [ -n "$managers" ] || exit 0
    # Only managers still in the root cgroup belong to the session that is
    # being opened; managers from other sessions are already in their own
    # session cgroups and must not be moved again.
    root_managers=
    for m in $managers; do
      [ "$(cut -d: -f3 "/proc/$m/cgroup" 2>/dev/null)" = "/" ] && root_managers="$root_managers $m"
    done
    managers=$root_managers
    [ -n "$managers" ] || exit 0

    is_managed() {
      p=$1
      while [ "$p" -gt 1 ] 2>/dev/null; do
        for m in $managers; do
          [ "$p" = "$m" ] && return 0
        done
        p=$(sed 's/^[0-9]* (.*) //' "/proc/$p/stat" 2>/dev/null | cut -d' ' -f2)
        [ -n "$p" ] || return 1
      done
      return 1
    }

    graft() {
      moved=0
      for d in /proc/[0-9]*; do
        p=''${d#/proc/}
        # only processes still in the root cgroup need moving
        [ "$(cut -d: -f3 "$d/cgroup" 2>/dev/null)" = "/" ] || continue
        [ "$(stat -c %u "$d" 2>/dev/null)" = "$uid" ] || continue
        direct=0
        ppid=$(sed 's/^[0-9]* (.*) //' "$d/stat" 2>/dev/null | cut -d' ' -f2)
        for m in $managers; do
          [ "$ppid" = "$m" ] && direct=1
        done
        [ "$direct" = 1 ] || is_managed "$p" || continue
        printf '%s\n' "$p" > "$procs" 2>/dev/null && moved=$((moved + 1))
      done
      echo "$moved"
    }

    graft
    # The manager forks its first services while it is still being moved,
    # and they can race the graft window; keep pulling managed processes out
    # of the root cgroup until the session has settled.  Detached so that PAM
    # (and therefore login) is not delayed.
    (
      trap 'true' HUP
      i=0
      while [ "$i" -lt 40 ]; do
        sleep 0.25
        graft >/dev/null
        i=$((i + 1))
      done
    ) </dev/null >/dev/null 2>&1 &
    exit 0
  '';
in
{
  options.dinit = {
    turnstile.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Run turnstiled and wire pam_turnstile into the login/greetd PAM
        stacks so that every login gets a dinit --user instance.
      '';
    };

    userDirs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra paths, relative to the user's home, created at user-dinit boot.";
    };

    userServices = lib.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
      default = { };
      description = ''
        dinit-service(5) settings for the per-user dinit instance, keyed by
        service name.  Rendered into /etc/dinit/user.
      '';
    };

    sessionCgroupHook = lib.mkOption {
      type = lib.types.package;
      default = sessionCgroupHook;
      description = ''
        PAM helper that grafts the turnstile-spawned user manager into the
        login session's cgroup, so logind (and therefore polkit agents) can
        attribute session processes to a session.  Exposed so that profiles
        which replace a PAM stack wholesale can still add it.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      assertions =
        let
          userServiceNames = lib.attrNames cfg.userServices;
          allowedRef =
            d:
            lib.elem d userServiceNames
            || d == "boot"
            || lib.hasSuffix ".target" d
            || lib.elem d [
              "system"
              "graphical.monitor"
            ];
          refsOf =
            svc:
            lib.toList (svc."depends-on" or [ ])
            ++ lib.toList (svc."waits-for" or [ ])
            ++ lib.toList (svc."before" or [ ])
            ++ lib.toList (svc."after" or [ ]);
          missingRefs = lib.concatLists (
            lib.mapAttrsToList (
              n: svc: map (d: "${n} -> ${d}") (lib.filter (d: !(allowedRef d)) (refsOf svc))
            ) cfg.userServices
          );
        in
        [
          {
            assertion = missingRefs == [ ];
            message = "dinit.userServices references missing services: " + lib.concatStringsSep " " missingRefs;
          }
        ];

      dinit.userServices = lib.mkMerge [
        userDirsService
        sessionBus
        dbusSetenv
        pipewireServices
      ];

      environment.etc."dinit/user".source = userDir;

    })

    (lib.mkIf (cfg.enable && turnstile.enable) {
      # Turnstile's dinit backend is configured by
      # /etc/turnstile/backend/dinit.conf and creates the user manager on
      # demand.  teach it where our user services live (the backend defaults
      # assume /usr/lib paths).
      environment.etc."turnstile/backend/dinit.conf".text = ''
        boot_dir="''${HOME}/.config/dinit.d/boot.d"
        system_boot_dir="/etc/dinit/user/boot.d"
        services_dir1="''${HOME}/.config/dinit.d"
        services_dir2="/etc/dinit/user"
        # dinit.userLogDir is below here; the directory must exist before
        # dinit tries to open the first service log file (as this user).
        mkdir -p "''${HOME}/.local/state/dinit" 2>/dev/null || true
      '';

      environment.etc."turnstile/turnstiled.conf".text = ''
        debug = no
        backend = dinit
        debug_stderr = no
        linger = maybe
        rundir_path = /run/user/%u
        manage_rundir = ${if (config.services.elogind.enable or false) then "no" else "yes"}
        export_dbus_address = yes
        login_timeout = 60
        root_session = no
      '';

      environment.systemPackages = [ pkgs.turnstile ];

      dinit.services.turnstiled = {
        type = "process";
        command = "${pkgs.turnstile}/bin/turnstiled";
        # systemd 的用户会话默认 nofile 是 524288，dinit 没有这个默认；
        # Proton/wineserver 要求 524288，否则游戏在 logo 阶段崩溃。
        # turnstiled 是 dinit --user 的父进程，用户会话里的所有进程都继承这个限制。
        "rlimit-nofile" = 524288;
        depends-on = [
          "tmpfiles"
          "local-fs"
          "dbusd"
        ];
        restart = true;
        "restart-delay" = 1;
        "log-type" = "buffer";
      };

      # The turnstile backend opens a PAM session for the user before it execs
      # dinit --user.  Its stack must contain a module that implements
      # pam_setcred (pam_unix), otherwise pam_setcred fails and no user manager
      # is spawned.
      security.pam.services.turnstiled.text = ''
        auth sufficient pam_rootok.so
        auth required pam_unix.so
        account required pam_unix.so
        session required pam_env.so conffile=/etc/security/pam_env.conf readenv=0
        session required pam_keyinit.so force revoke
        session required pam_umask.so usergroups umask=022
        session required pam_unix.so
        session required pam_limits.so
      '';

      # pam_turnstile must be in the session stack of every login path.
      # pam_exec follows it so the manager exists by the time it runs.
      security.pam.services.login.text = lib.mkAfter ''
        session optional ${pkgs.turnstile}/lib/security/pam_turnstile.so
        session optional ${pamExec} type=open_session quiet_log ${sessionCgroupHook}
      '';
      security.pam.services.su.text = lib.mkAfter ''
        session optional ${pkgs.turnstile}/lib/security/pam_turnstile.so
      '';
    })

    (lib.mkIf (cfg.enable && turnstile.enable && config.services.greetd.enable) {
      security.pam.services.greetd.text = lib.mkAfter ''
        session optional ${pkgs.turnstile}/lib/security/pam_turnstile.so
        session optional ${pamExec} type=open_session quiet_log ${sessionCgroupHook}
      '';
    })

  ];
}
