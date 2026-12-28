# dinit 系统/用户会话健康检查。
#
# 与 NixOS 模块一样：必需服务列表、字体等检查由配置层通过选项设置；
# 应用模块自己的检查由各模块追加；脚本本身在模块里生成。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.dinit-health;

  serviceList = lib.concatStringsSep " " cfg.services;
  pipewireEnabled = (config.services ? pipewire) && (config.services.pipewire.enable or false);
  userServiceList = lib.concatStringsSep " " (
    lib.unique (
      [
        "dbus"
        "dbus-setenv"
      ]
      ++ lib.optionals pipewireEnabled [
        "pipewire"
        "wireplumber"
        "pipewire-pulse"
      ]
      ++ cfg.userServices
    )
  );
  userServicesNotInDenialList = lib.concatStringsSep " " cfg.userServicesNotInDenial;

  healthCheck = pkgs.writeShellScript "dinit-health" ''
    set -u
    out=/run/dinit-health.log
    : > "$out"
    fail=0
    say() { echo "$*" | tee -a "$out"; }
    ok() { say "OK   $*"; }
    bad() { say "FAIL $*"; fail=1; }
    check_svc() {
      if ${pkgs.dinit}/bin/dinitctl is-started "$1" >/dev/null 2>&1; then ok "service $1"; else bad "service $1"; fi
    }
    services="${serviceList}"
    i=0
    # mihomo can briefly exit and be restarted while the network interface is
    # coming up during boot; allow one restart before declaring the service down.
    while [ "$i" -lt 120 ]; do
      missing=0
      for s in $services; do
        ${pkgs.dinit}/bin/dinitctl is-started "$s" >/dev/null 2>&1 || missing=1
      done
      [ "$missing" = 0 ] && break
      i=$((i + 1))
      sleep 0.25
    done
    for s in $services; do
      check_svc "$s"
    done
    if [ -e /run/boot/activation.failed ]; then
      bad "stage-2 activation failed (see /run/activate.log)"
    fi
    if [ -e /run/boot/local-fs.failed ]; then
      bad "local-fs had mount failures (see local-fs service log)"
    fi
    if [ -e /run/boot/cgroup-setup.failed ]; then
      bad "cgroup setup failed (see /run/cgroup-setup.log)"
    fi
    if ${pkgs.util-linux}/bin/mountpoint -q /dev/shm; then ok "/dev/shm mounted"; else bad "/dev/shm missing"; fi
    ${lib.optionalString (cfg.fontconfigCheck != null) ''
      if ${pkgs.fontconfig}/bin/fc-match ${lib.escapeShellArg cfg.fontconfigCheck.match} 2>/dev/null \
        | grep -qi ${lib.escapeShellArg cfg.fontconfigCheck.expect}; then
        ok "${cfg.fontconfigCheck.match}"
      else
        bad "${cfg.fontconfigCheck.match}"
      fi
    ''}
    ${cfg.extraChecks}
    say "--- sessions ---"
    ${pkgs.elogind}/bin/loginctl list-sessions >> "$out" 2>&1 || bad "loginctl"
    say "--- summary: $([ "$fail" -eq 0 ] && echo PASS || echo FAIL) ---"
    exit "$fail"
  '';

  # Periodic re-check of the system health.  The one-shot dinit-health
  # service still provides the boot-time gate; this service records changes
  # to the failure set into a persistent event log so a transient or later
  # failure is visible without waiting for the next reboot.
  healthWatchdog = pkgs.writeShellScript "dinit-health-watchdog" ''
    set -u
    events=/var/log/dinit/health-events.log
    prev=/run/dinit-health.prev-failures
    record() {
      now=$(${pkgs.gnugrep}/bin/grep -E '^FAIL' /run/dinit-health.log 2>/dev/null || true)
      old=$(${pkgs.coreutils}/bin/cat "$prev" 2>/dev/null || true)
      if [ "$now" != "$old" ]; then
        ${pkgs.coreutils}/bin/mkdir -p /var/log/dinit 2>/dev/null || true
        {
          if [ -n "$now" ]; then
            printf '%s\n%s\n' "$(${pkgs.coreutils}/bin/date -Is)" "$now"
          else
            printf '%s\nOK\n' "$(${pkgs.coreutils}/bin/date -Is)"
          fi
        } >> "$events" 2>/dev/null || true
        printf '%s\n' "$now" > "$prev" 2>/dev/null || true
      fi
    }
    record
    while true; do
      ${pkgs.coreutils}/bin/sleep ${toString cfg.watchdogInterval}
      ${healthCheck} >/dev/null 2>&1 || true
      record
    done
  '';

  userHealthCheck = pkgs.writeShellScript "dinit-health-user" ''
    set -u
    out="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/dinit-health.log"
    : > "$out"
    fail=0
    say() { echo "$*" | tee -a "$out"; }
    ok() { say "OK   $*"; }
    bad() { say "FAIL $*"; fail=1; }
    check_svc() {
      if ${pkgs.dinit}/bin/dinitctl --user is-started "$1" >/dev/null 2>&1; then ok "user service $1"; else bad "user service $1"; fi
    }
    for s in ${userServiceList}; do
      check_svc "$s"
    done
    ${lib.optionalString (cfg.userServicesNotInDenial != [ ]) ''
      if ! ${pkgs.procps}/bin/pgrep -u "$(${pkgs.coreutils}/bin/id -u)" -x deniald >/dev/null 2>&1; then
        for s in ${userServicesNotInDenialList}; do
          check_svc "$s"
        done
      fi
    ''}

    # Walk up to the user dinit manager.  This works both when the health
    # script is exec'd directly by dinit and when a periodic wrapper shell
    # is the parent.
    target="''${PPID:-}"
    while [ -n "$target" ] && [ "$target" -gt 1 ] 2>/dev/null; do
      [ "$(${pkgs.coreutils}/bin/cat "/proc/$target/comm" 2>/dev/null)" = "dinit" ] && break
      target=$(${pkgs.gawk}/bin/awk '/^PPid:/{print $2; exit}' "/proc/$target/status" 2>/dev/null)
    done
    if [ -z "$target" ] || [ "$target" = "1" ] || [ "$target" = "0" ] \
       || [ "$(${pkgs.coreutils}/bin/cat "/proc/$target/comm" 2>/dev/null)" != "dinit" ]; then
      target=$(${pkgs.procps}/bin/pgrep -u "$(id -u)" -x dinit 2>/dev/null | head -1)
    fi
    target=''${target:-$$}
    mapped=0
    i=0
    while [ "$i" -lt 60 ]; do
      if ${pkgs.dbus}/bin/dbus-send --system --print-reply --dest=org.freedesktop.login1 \
        /org/freedesktop/login1 org.freedesktop.login1.Manager.GetSessionByPID "uint32:$target" \
        >/dev/null 2>&1; then
        mapped=1
        break
      fi
      i=$((i + 1))
      sleep 0.25
    done
    # turnstiled starts the user manager outside logind's session cgroup;
    # GetSessionByPID(user-manager) therefore fails even though the user has
    # an active logind session.  Fall back to checking the user's sessions.
    if [ "$mapped" != 1 ] && ${pkgs.elogind}/bin/loginctl list-sessions --no-legend 2>/dev/null \
      | ${pkgs.gawk}/bin/awk -v uid="$(${pkgs.coreutils}/bin/id -u)" '$2 == uid { found=1 } END { exit !found }'; then
      mapped=1
    fi
    if [ "$mapped" = 1 ]; then
      ok "logind session for user"
    else
      bad "no active logind session for user"
    fi
    if [ -r /run/dinit-health.log ] && ${pkgs.gnugrep}/bin/grep -q 'summary: FAIL' /run/dinit-health.log; then
      bad "system dinit-health reported FAIL"
    fi
    say "--- summary: $([ "$fail" -eq 0 ] && echo PASS || echo FAIL) ---"
    state="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/dinit-health.last-failures"
    current_failures=$(${pkgs.gnugrep}/bin/grep -E '^FAIL' "$out" 2>/dev/null || true)
    if [ -n "$current_failures" ]; then
      previous=$(${pkgs.coreutils}/bin/cat "$state" 2>/dev/null || true)
      if [ "$current_failures" != "$previous" ]; then
        ${pkgs.libnotify}/bin/notify-send -u critical "dinit-health" \
          "$(printf '%s\n' "$current_failures" | head -5)" >/dev/null 2>&1 || true
        printf '%s\n' "$current_failures" > "$state" 2>/dev/null || true
      fi
    else
      ${pkgs.coreutils}/bin/rm -f "$state" 2>/dev/null || true
    fi
    exit "$fail"
  '';

  healthPkg = pkgs.runCommand "dinit-health-pkg" { } ''
    mkdir -p $out/bin
    ln -s ${healthCheck} $out/bin/dinit-health
  '';
in
{
  options.services.dinit-health = {
    enable = lib.mkEnableOption "dinit health checks";

    services = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "System dinit services that must be started.";
    };

    fontconfigCheck = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.submodule {
          options = {
            match = lib.mkOption { type = lib.types.str; };
            expect = lib.mkOption { type = lib.types.str; };
          };
        }
      );
      default = null;
      description = "Check that `fc-match <match>` output contains `expect`.";
    };

    extraChecks = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Extra shell commands appended to the system health check.";
    };

    userServices = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra per-user dinit services that must be started.";
    };

    userServicesNotInDenial = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Per-user dinit services that are expected only outside a Denial session.";
    };

    watchdogInterval = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 300;
      description = ''
        Seconds between periodic system health re-checks.  Zero disables the
        system watchdog service.
      '';
    };

    userWatchdogInterval = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 300;
      description = ''
        Seconds between per-user health re-checks.  Zero keeps the user health
        service as a one-shot check after login.
      '';
    };
  };

  config = lib.mkMerge [
    # 健康检查脚本的模块参数始终提供：其他模块会引用它们，
    # 即使本机禁用了 dinit-health 也要能求值。
    {
      _module.args = {
        inherit healthCheck userHealthCheck healthPkg;
      };
    }
    (lib.mkIf cfg.enable {
      environment.systemPackages = [ healthPkg ];

      dinit.services.dinit-health = {
        type = "scripted";
        command = "${healthCheck}";
        depends-on = [ "local-fs" ];
        restart = false;
        "log-type" = "buffer";
      };
    })
    (lib.mkIf cfg.enable {
      dinit.userServices.dinit-health = {
        type = "process";
        command = pkgs.writeShellScript "dinit-health-user-start" ''
          ${pkgs.coreutils}/bin/sleep 20
          ${
            if cfg.userWatchdogInterval == 0 then
              ''
                exec ${userHealthCheck}
              ''
            else
              ''
                while true; do
                  ${userHealthCheck} >/dev/null 2>&1 || true
                  ${pkgs.coreutils}/bin/sleep ${toString cfg.userWatchdogInterval}
                done
              ''
          }
        '';
        depends-on = [ "login.target" ];
        restart = cfg.userWatchdogInterval != 0;
        "log-type" = "buffer";
      };
    })
    (lib.mkIf (cfg.enable && cfg.watchdogInterval > 0) {
      dinit.services.dinit-health-watchdog = {
        type = "process";
        command = "${healthWatchdog}";
        depends-on = [ "local-fs" ];
        waits-for = [ "dinit-health" ];
        restart = true;
        "restart-delay" = 5;
        "log-type" = "buffer";
      };
    })
  ];
}
