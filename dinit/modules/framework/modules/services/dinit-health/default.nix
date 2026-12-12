# dinit 系统/用户会话健康检查。
#
# 与 NixOS 模块一样：必需服务列表、字体/输入法/portal 等检查都由 host
# 通过选项设置；脚本本身在模块里生成。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.dinit-health;

  serviceList = lib.concatStringsSep " " cfg.services;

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
    while [ "$i" -lt 40 ]; do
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
    if ${pkgs.util-linux}/bin/mountpoint -q /dev/shm; then ok "/dev/shm mounted"; else bad "/dev/shm missing"; fi
    ${lib.optionalString (cfg.fontconfigCheck != null) ''
      if ${pkgs.fontconfig}/bin/fc-match ${lib.escapeShellArg cfg.fontconfigCheck.match} 2>/dev/null \
        | grep -qi ${lib.escapeShellArg cfg.fontconfigCheck.expect}; then
        ok "${cfg.fontconfigCheck.match}"
      else
        bad "${cfg.fontconfigCheck.match}"
      fi
    ''}
    ${lib.optionalString cfg.fcitxCheck ''
      if [ -e /run/current-system/sw/share/fcitx5/addon/rime.conf ]; then ok "fcitx5 rime addon"; else bad "fcitx5 rime addon"; fi
    ''}
    ${lib.optionalString cfg.portalCheck ''
      if [ -e /etc/xdg/xdg-desktop-portal/umbriel-portals.conf ]; then ok "luciole portal config"; else bad "luciole portal config"; fi
    ''}
    ${lib.optionalString (cfg.greeterLog != null) ''
      if [ -s ${lib.escapeShellArg cfg.greeterLog} ]; then
        if grep -q "falling back" ${lib.escapeShellArg cfg.greeterLog}; then bad "greeter used agreety fallback"; else ok "noctalia-greeter"; fi
      else
        say "no noctalia-greeter log yet"
      fi
    ''}
    ${cfg.extraChecks}
    say "--- sessions ---"
    ${pkgs.elogind}/bin/loginctl list-sessions >> "$out" 2>&1 || bad "loginctl"
    say "--- summary: $([ "$fail" -eq 0 ] && echo PASS || echo FAIL) ---"
    exit "$fail"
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
    for s in dbus dbus-setenv pipewire wireplumber pipewire-pulse fcitx5 noctalia ${lib.concatStringsSep " " cfg.userServices}; do
      check_svc "$s"
    done
    wayland=0
    for s in "''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"/wayland-*; do
      [ -S "$s" ] && wayland=1
    done
    if [ "$wayland" = 1 ]; then
      ok "wayland socket"
      if ${pkgs.dinit}/bin/dinitctl --user is-started umbriel >/dev/null 2>&1; then ok "user service umbriel"; else bad "user service umbriel"; fi
    else
      bad "wayland socket (compositor not running)"
    fi
    target=$(${pkgs.procps}/bin/pgrep -u "$(id -u)" -x dinit 2>/dev/null | head -1)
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
    if [ "$mapped" = 1 ]; then
      ok "logind session for user manager"
    else
      bad "logind session for user manager (polkit agent will be disabled)"
    fi
    say "--- summary: $([ "$fail" -eq 0 ] && echo PASS || echo FAIL) ---"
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

    fcitxCheck = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Check that the fcitx5 rime addon is installed.";
    };

    portalCheck = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Check that the umbriel xdg-desktop-portal config exists.";
    };

    greeterLog = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Greeter log file to inspect for the agreety fallback.";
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
  };

  config = lib.mkMerge [
    # 健康检查脚本的模块参数始终提供：其他模块（例如 fcitx5 的 user service）
    # 会引用它，即使本机禁用了 dinit-health 也要能求值。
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
  ];
}
