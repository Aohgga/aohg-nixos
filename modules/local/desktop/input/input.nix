# 本地模块：输入法（fcitx5/rime）、ssh-agent 与会话健康检查。
#
# 对外接口：aohg.desktop.input.{enable,fcitx5.enable}。
# fcitx5/rime/wl-kbptr 的用户配置值在系统配置里设置为
# aohg.home.users.<user>.xdg.*.files（由 modules/home.nix 部署）。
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
in
{
  options.aohg.desktop.input = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the input stack (fcitx5, ssh-agent, user health check).";
    };

    fcitx5.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable fcitx5 as a user service.";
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

    # gnome-keyring 50 移除了它的 ssh 组件；gcr-ssh-agent 是替代品。
    dinit.userServices.ssh-agent = {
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

    # 会话侧健康检查（不阻塞登录）。
    dinit.userServices.dinit-health = {
      type = "process";
      command = "${pkgs.writeShellScript "dinit-health-user-start" ''
        ${pkgs.coreutils}/bin/sleep 20
        exec ${userHealthCheck}
      ''}";
      depends-on = [ "login.target" ];
      restart = false;
      "log-type" = "buffer";
    };

    services.udev.packages = [
      (pkgs.writeTextDir "etc/udev/rules.d/99-uinput.rules" ''
        KERNEL=="uinput", GROUP="input", MODE="0660", TAG+="uaccess"
      '')
      pkgs.steam-devices-udev-rules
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
