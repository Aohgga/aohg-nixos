{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.logind;

  format = pkgs.formats.systemd { };

  # elogind 由 dinit 启动，但 D-Bus 激活仍可能先拉起一个实例；这时 dinit
  # 启动的 elogind 会因 already running 退出，造成重启循环和 dinit-health
  # FAIL。用 supervisor 运行 elogind：若输给 D-Bus 激活实例，就接管仍在
  # 运行的 PID，直到它退出后再让 dinit 重启；不改 elogind 包本身。
  elogindStart = pkgs.writeShellScript "elogind-start" ''
    set -u
    export SYSTEMD_LOG_TARGET=syslog

    elogind=${pkgs.elogind}/libexec/elogind
    pidfile=/run/elogind.pid
    child=
    adopted=

    is_other_elogind() {
      pid=$1
      [ -n "$pid" ] || return 1
      case "$pid" in
        *[!0-9]*) return 1 ;;
      esac
      kill -0 "$pid" 2>/dev/null || return 1
      case "$(${pkgs.coreutils}/bin/cat "/proc/$pid/comm" 2>/dev/null)" in
        elogind*) return 0 ;;
        *) return 1 ;;
      esac
    }

    stop() {
      trap ':' TERM INT HUP
      if [ -n "$child" ] && kill -0 "$child" 2>/dev/null; then
        kill -TERM "$child" 2>/dev/null || true
        wait "$child" 2>/dev/null || true
      fi
      if [ -z "$adopted" ]; then
        other=$(${pkgs.coreutils}/bin/cat "$pidfile" 2>/dev/null || true)
        if [ "$other" != "$child" ] && is_other_elogind "$other"; then
          adopted=$other
        fi
      fi
      if [ -n "$adopted" ] && kill -0 "$adopted" 2>/dev/null; then
        kill -TERM "$adopted" 2>/dev/null || true
        i=0
        while kill -0 "$adopted" 2>/dev/null && [ "$i" -lt 50 ]; do
          ${pkgs.coreutils}/bin/sleep 0.1
          i=$((i + 1))
        done
        kill -KILL "$adopted" 2>/dev/null || true
      fi
      exit 0
    }

    trap stop TERM INT HUP

    "$elogind" &
    child=$!
    wait "$child" || true

    # 如果 dinit 的实例输给了 D-Bus 激活实例，保持服务进程存活并监控
    # 仍在运行的实例；等它退出后再让 dinit 重启。
    other=$(${pkgs.coreutils}/bin/cat "$pidfile" 2>/dev/null || true)
    if [ "$other" != "$child" ] && is_other_elogind "$other"; then
      adopted=$other
      while kill -0 "$adopted" 2>/dev/null; do
        ${pkgs.coreutils}/bin/sleep 1
      done
    fi
    exit 1
  '';
in
{
  options.services.logind = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to enable [elogind](${pkgs.elogind.meta.homepage}) as a system service.
      '';
    };

    settings.Login = lib.mkOption {
      inherit ((pkgs.formats.keyValue { })) type;
      default = { };
      description = ''
        `elogind` login manager configuration. See {manpage}`logind.conf(5)`
        for additional details.
      '';
    };

  };

  config = lib.mkIf cfg.enable {
    dinit.services.elogind = {
      type = "process";
      command = elogindStart;
      depends-on = [ "dbusd" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    services.dbus.packages = [ pkgs.elogind ];
    services.udev.packages = [ pkgs.elogind ];

    environment.systemPackages = [ pkgs.elogind ];

    environment.etc."elogind/logind.conf.d/00-nixos.conf".source = format.generate "logind.conf" {
      inherit (cfg.settings) Login;
    };
  };
}
