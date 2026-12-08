# dinit-health 脚本（系统和用户会话检查）。
{
  config,
  lib,
  pkgs,
  ...
}:
let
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
    services="dbusd elogind polkitd greetd NetworkManager nix-daemon turnstiled agenix crond power-profiles-daemon scx-loader"
    # 其中某些服务（尤其是 polkitd）在这个启动时检查运行的时候可能仍在启动；
    # 等待它们，而不是报告错误的 FAIL。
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
    # 用户会话服务由 dinit-health-user 检查，它在会话内部运行
    #（本脚本在启动时、登录之前运行，因此此时
    # 用户管理器尚不存在）。
    if ${pkgs.fontconfig}/bin/fc-match "WenQuanYi WenQuanYi Bitmap Song" 2>/dev/null | grep -qi wenquanyi; then
      ok "WenQuanYi bitmap font"
    else
      bad "WenQuanYi bitmap font"
    fi
    if [ -e /run/current-system/sw/share/fcitx5/addon/rime.conf ]; then ok "fcitx5 rime addon"; else bad "fcitx5 rime addon"; fi
    if [ -e /etc/xdg/xdg-desktop-portal/umbriel-portals.conf ]; then ok "luciole portal config"; else bad "luciole portal config"; fi
    if [ -s /tmp/noctalia-greeter.log ]; then
      if grep -q "falling back" /tmp/noctalia-greeter.log; then bad "greeter used agreety fallback"; else ok "noctalia-greeter"; fi
    else
      # 健康检查可能在 greetd 启动 greeter 之前运行
      say "no noctalia-greeter log yet"
    fi
    say "--- sessions ---"
    ${pkgs.elogind}/bin/loginctl list-sessions >> "$out" 2>&1 || bad "loginctl"
    say "--- summary: $([ "$fail" -eq 0 ] && echo PASS || echo FAIL) ---"
    exit "$fail"
  '';

  healthPkg = pkgs.runCommand "dinit-health-pkg" { } ''
    mkdir -p $out/bin
    ln -s ${healthCheck} $out/bin/dinit-health
  '';
  # 系统健康检查在启动时、登录之前运行；用户会话
  # 仅由这个脚本检查，它在用户的 dinit 实例内运行。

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
    for s in dbus dbus-setenv pipewire wireplumber pipewire-pulse fcitx5 noctalia ${
      lib.optionalString (config.dinit.userServices ? mouselook) "mouselook"
    }; do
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
    # polkit agent 只有在 logind 能把会话的进程映射起来时才工作。
    # 检查用户管理器本身：它启动的所有东西都继承它的
    # cgroup。登录刚结束时 PAM cgroup 嫁接可能仍在稳定中，
    # 因此先重试一段时间，再判定失败。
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
in
{
  _module.args = {
    inherit healthCheck healthPkg userHealthCheck;
  };

  environment.systemPackages = [ healthPkg ];
}
