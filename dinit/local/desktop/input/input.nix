# 本地模块：输入法（fcitx5/rime）、ssh-agent 与会话健康检查。
#
# 对外接口：aohg.desktop.input.{enable,fcitx5.enable,sshAgent.enable,healthCheck.enable}。
# fcitx5/rime/wl-kbptr 的用户配置值在系统配置里设置为
# aohg.home.xdg.config.files（由 modules/home.nix 部署）。
{
  config,
  lib,
  pkgs,
  fcitx5Rime,
  userHealthCheck,
  ...
}:
let
  cfg = config.aohg.desktop.input;
  healthInterval = config.services.dinit-health.userWatchdogInterval or 300;
in
{
  options.aohg.desktop.input = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable the input stack packages and udev rules.";
    };

    fcitx5.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable fcitx5 as a user service.";
    };

    sshAgent.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Start the gcr ssh-agent user service.";
    };

    healthCheck.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Start the session-side dinit-health user service.";
    };
  };

  config = lib.mkIf cfg.enable {
    dinit.fcitx5 = lib.mkIf cfg.fcitx5.enable {
      enable = true;
      package = pkgs.qt6Packages.fcitx5-with-addons.override {
        addons = [
          fcitx5Rime
          pkgs.fcitx5-gtk
        ];
      };
    };

    dinit.userServices = lib.mkMerge [
      (lib.mkIf cfg.sshAgent.enable {
        # gnome-keyring 50 移除了它的 ssh 组件；gcr-ssh-agent 是替代品。
        ssh-agent = {
          type = "process";
          command = "${pkgs.writeShellScript "gcr-ssh-agent-start" ''
            export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
            ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$XDG_RUNTIME_DIR/gcr"
            exec ${pkgs.gcr_4}/libexec/gcr-ssh-agent -d "$XDG_RUNTIME_DIR/gcr"
          ''}";
          depends-on = [ "dbus-setenv" ];
          restart = true;
          "restart-delay" = 1;
          "log-type" = "buffer";
        };
      })

      (lib.mkIf cfg.healthCheck.enable {
        # 会话侧健康检查（不阻塞登录）。
        dinit-health = {
          type = "process";
          command = "${pkgs.writeShellScript "dinit-health-user-start" ''
            ${pkgs.coreutils}/bin/sleep 20
            ${if healthInterval == 0 then ''
              exec ${userHealthCheck}
            '' else ''
              while true; do
                ${userHealthCheck} >/dev/null 2>&1 || true
                ${pkgs.coreutils}/bin/sleep ${toString healthInterval}
              done
            ''}
          ''}";
          depends-on = [ "login.target" ];
          restart = healthInterval != 0;
          "log-type" = "buffer";
        };
      })
    ];

    # uinput 规则属于 ydotool（只在 Legion 启用），放在主机层。
    # systemd 的 services.libinput.enable 会装 libinput 的 udev 规则；dinit
    # 框架没有这个模块，这里至少把规则包补上。
    services.udev.packages = [
      pkgs.steam-devices-udev-rules
      pkgs.libinput
    ];

    environment.systemPackages = with pkgs; [
      fcitx5
      fcitx5-gtk
      qt6Packages.fcitx5-configtool
      fcitx5Rime
      rime-ice
    ];
  };
}
