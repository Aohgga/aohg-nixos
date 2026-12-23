# Denial（dinit）。
#
# Denial 的会话启动器在没有 systemd 用户实例时退化为 launcher process；
# Denial 自己启动 polkit agent，portal 由 D-Bus 激活。
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.denial;
  dinitctl = "${config.dinit.package}/bin/dinitctl";
  polkitAgentCommand =
    if cfg.polkitAgent.enable then cfg.polkitAgent.command else "${pkgs.coreutils}/bin/true";

  # Denial 在非 systemd 会话里只发布 D-Bus 激活环境，不会设置 dinit 用户
  # 管理器的 WAYLAND_DISPLAY，因此 turnstile 的 graphical.target 不会被
  # 触发。这里在会话启动后找到新的 Wayland socket，把会话环境写进 dinit，
  # 再触发 graphical.target，让 PipeWire / Droidloom / 密度服务跟着会话走。
  denialSession = pkgs.writeShellScript "denial-session-dinit" ''
    set -eu
    printf 'denial session: WAYLAND_DISPLAY=%s WAYLAND_SOCKET=%s DISPLAY=%s\n' \
      "''${WAYLAND_DISPLAY-<unset>}" "''${WAYLAND_SOCKET-<unset>}" "''${DISPLAY-<unset>}" \
      >>/tmp/denial-session.log
    exec >>/tmp/denial-session.log 2>&1
    # greetd 的会话环境可能沿用上一个 greeter 的 WAYLAND_DISPLAY；
    # Denial 会因此认为自己是在已有 Wayland 会话里二次启动。
    unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY
    unset XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_SESSION_TYPE
    export XDG_SESSION_TYPE=wayland
    export XDG_CURRENT_DESKTOP=Denial
    export XDG_SESSION_DESKTOP=Denial
    runtime="''${XDG_RUNTIME_DIR:?}"
    before=" "
    for socket in "$runtime"/wayland-*; do
      if [ -S "$socket" ]; then
        before="$before''${socket##*/} "
      fi
    done
    (
      tries=0
      while [ "$tries" -lt 300 ]; do
        for socket in "$runtime"/wayland-*; do
          [ -S "$socket" ] || continue
          name="''${socket##*/}"
          case "$before" in
            *" $name "*) continue ;;
          esac
          if ${dinitctl} --user --quiet setenv \
            WAYLAND_DISPLAY="$name" \
            XDG_SESSION_TYPE=wayland \
            XDG_CURRENT_DESKTOP=Denial \
            XDG_SESSION_DESKTOP=Denial; then
            ${dinitctl} --user --quiet trigger graphical.target || true
            ${dinitctl} --user --quiet start graphical.target >/dev/null 2>&1 || true
            ${dinitctl} --user --quiet start denial-polkit-agent >/dev/null 2>&1 || true
            exit 0
          fi
        done
        ${pkgs.coreutils}/bin/sleep 0.1
        tries=$((tries + 1))
      done
    ) </dev/null >/dev/null 2>&1 &
    exec ${cfg.package}/bin/denial-session "$@"
  '';

  denialDesktop = pkgs.writeTextDir "share/wayland-sessions/denial.desktop" ''
    [Desktop Entry]
    Name=Denial
    Comment=Flutter-native Wayland compositor and desktop shell
    Exec=${denialSession}
    TryExec=${denialSession}
    Type=Application
    DesktopNames=Denial
    Keywords=wayland;compositor;flutter;rust;
  '';
in
{
  environment.systemPackages = [
    cfg.package
    pkgs.xwayland
    pkgs.zenity
  ];

  environment.pathsToLink = [ "/share/wayland-sessions" ];

  # 替换包里自带的 denial.desktop，让登录会话走 dinit 会话包装器。
  # system profile 的 buildEnv 忽略冲突；extraSetup 在构建后覆盖同名链接。
  environment.extraSetup = lib.mkAfter ''
    ln -sfn ${denialDesktop}/share/wayland-sessions/denial.desktop \
      "$out/share/wayland-sessions/denial.desktop"
  '';

  fonts.packages = [ pkgs.source-han-sans ];

  aohg.polkit.enable = true;
  hardware.i2c.enable = lib.mkDefault cfg.ddc.enable;
  programs.dconf.enable = lib.mkDefault true;

  services.dbus.packages = [ cfg.package ];

  # Denial 在 systemd 下由 denial-session.target 拉起 polkit agent；dinit
  # 没有这个 target，改由会话包装器在 Denial 登录后启动本服务。
  dinit.userServices.denial-polkit-agent = {
    type = "process";
    command = pkgs.writeShellScript "denial-polkit-agent-start" ''
      umask 0077
      exec ${polkitAgentCommand}
    '';
    depends-on = [
      "dbus"
      "graphical.target"
    ];
    boot = false;
    restart = "on-failure";
    "restart-delay" = 1;
    "stop-timeout" = 5;
    "log-type" = "buffer";
  };

  xdg.portal.portals = [
    pkgs.xdg-desktop-portal-wlr
    cfg.package
  ];

  environment.etc = {
    "xdg/xdg-desktop-portal/denial-portals.conf".text = ''
      [preferred]
      default=gtk
      org.freedesktop.impl.portal.Access=denial;gtk
      org.freedesktop.impl.portal.FileChooser=${config.aohg.portal.fileChooser}
      org.freedesktop.impl.portal.Inhibit=denial
      org.freedesktop.impl.portal.RemoteDesktop=denial
      org.freedesktop.impl.portal.ScreenCast=wlr
      org.freedesktop.impl.portal.Screenshot=wlr
      org.freedesktop.impl.portal.Settings=denial;gtk
    '';
    "xdg/xdg-desktop-portal-wlr/Denial".source =
      "${cfg.package}/etc/xdg/xdg-desktop-portal-wlr/Denial";
  };

  aohg.pam.environment = lib.mkMerge [
    { DENIAL_POLKIT_AGENT.default = "0"; }
  ];
}
