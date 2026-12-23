# 通用桌面输入栈：fcitx5/rime、gcr ssh-agent、会话健康检查与相关设备规则。
{
  config,
  lib,
  pkgs,
  userHealthCheck ? null,
  ...
}:
let
  cfg = config.aohg.desktop.input;
  fcitx5Rime = pkgs.fcitx5-rime.override {
    rimeDataPkgs = [ pkgs.rime-ice ];
  };
  fcitx5Package = pkgs.qt6Packages.fcitx5-with-addons.override {
    addons = [
      fcitx5Rime
      pkgs.fcitx5-gtk
    ];
  };
  healthInterval = config.services.dinit-health.userWatchdogInterval or 300;
  sshAgentStart = pkgs.writeShellScript "gcr-ssh-agent-start" ''
    export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
    ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$XDG_RUNTIME_DIR/gcr"
    exec ${pkgs.gcr_4}/libexec/gcr-ssh-agent -d "$XDG_RUNTIME_DIR/gcr"
  '';
in
{
  options.aohg.desktop.input = {
    enable = lib.mkEnableOption "desktop input stack packages";
    fcitx5.enable = lib.mkEnableOption "fcitx5";
    sshAgent.enable = lib.mkEnableOption "gcr ssh-agent user service";
    healthCheck.enable = lib.mkEnableOption "user session health check";
    dinit-health.enable = lib.mkEnableOption "dinit health checks for the input stack";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      environment.systemPackages = with pkgs; [
        fcitx5
        fcitx5-gtk
        qt6Packages.fcitx5-configtool
        fcitx5Rime
        rime-ice
      ];
    })
    (
      lib.mkMerge [
          (lib.mkIf cfg.fcitx5.enable {
            dinit.userServices.fcitx5 = {
              type = "process";
              command = pkgs.writeShellScript "dinit-fcitx5-start" ''
                export WAYLAND_DISPLAY="''${WAYLAND_DISPLAY:-wayland-0}"
                _i=0
                while [ "$_i" -lt 100 ]; do
                  [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break
                  ${pkgs.coreutils}/bin/sleep 0.1
                  _i=$((_i + 1))
                done
                ${pkgs.procps}/bin/pkill -x fcitx5 2>/dev/null || true
                ${pkgs.coreutils}/bin/sleep 0.2
                exec ${fcitx5Package}/bin/fcitx5 -r
              '';
              depends-on = [ "dbus-setenv" ];
              "stop-timeout" = 5;
              restart = true;
              "restart-delay" = 1;
              "log-type" = "buffer";
              boot = false;
            };
          })
          (lib.mkIf (cfg.dinit-health.enable && cfg.fcitx5.enable) {
            services.dinit-health.userServices = [ "fcitx5" ];
            services.dinit-health.extraChecks = ''
              if [ -e /run/current-system/sw/share/fcitx5/addon/rime.conf ]; then ok "fcitx5 rime addon"; else bad "fcitx5 rime addon"; fi
            '';
          })
          (lib.mkIf cfg.sshAgent.enable {
            dinit.userServices.ssh-agent = {
              type = "process";
              command = sshAgentStart;
              depends-on = [ "dbus-setenv" ];
              restart = true;
              "restart-delay" = 1;
              "log-type" = "buffer";
            };
          })
          (lib.mkIf cfg.healthCheck.enable {
            dinit.userServices.dinit-health = {
              type = "process";
              command = pkgs.writeShellScript "dinit-health-user-start" ''
                ${pkgs.coreutils}/bin/sleep 20
                ${
                  if healthInterval == 0 then
                    ''
                      exec ${userHealthCheck}
                    ''
                  else
                    ''
                      while true; do
                        ${userHealthCheck} >/dev/null 2>&1 || true
                        ${pkgs.coreutils}/bin/sleep ${toString healthInterval}
                      done
                    ''
                }
              '';
              depends-on = [ "login.target" ];
              restart = healthInterval != 0;
              "log-type" = "buffer";
            };
          })
          (lib.mkIf cfg.enable {
            # 框架没有 libinput 模块，手动补 udev 规则包。
            services.udev.packages = [
              pkgs.steam-devices-udev-rules
              pkgs.libinput
            ];
          })
      ]
    )
  ];
}
