# Legion 主机：desktop/input.nix
{
  pkgs,
  aohgPkgs,
  fcitx5Rime,
  userHealthCheck,
  ...
}:
{
  dinit.fcitx5 = {
    enable = true;
    package = pkgs.qt6Packages.fcitx5-with-addons.override {
      addons = [
        fcitx5Rime
        pkgs.fcitx5-gtk
      ];
    };
  };

  # gnome-keyring 50 移除了它的 ssh 组件；gcr-ssh-agent 是
  # 替代品，通过运行中的 keyring 守护进程存储/加载密钥。
  # PAM 会为每个会话导出 SSH_AUTH_SOCK=/run/user/1000/gcr/ssh。

  dinit.userServices.ssh-agent = {
    type = "process";
    command = "${pkgs.writeShellScript "gcr-ssh-agent-start" ''
      export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
      # gcr-ssh-agent 想监听 "$XDG_RUNTIME_DIR/gcr/ssh"，但它自己
      # 不会创建这个目录（否则会因 ENOENT 失败）。
      ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$XDG_RUNTIME_DIR/gcr"
      exec ${pkgs.gcr_4}/libexec/gcr-ssh-agent -d "$XDG_RUNTIME_DIR/gcr"
    ''}";
    depends-on = [ "dbus-setenv" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  dinit.userServices.mouselook = {
    type = "process";
    # ydotoold 是系统服务，用户会话有时比它先起来；直接连会
    # "cannot connect /run/ydotoold/socket: Connection refused"，
    # 然后被 dinit 的重启限制停掉（turnstiled 日志里刷一堆错误）。
    command = pkgs.writeShellScript "mouselook-start" ''
      _i=0
      while [ "$_i" -lt 100 ] && [ ! -S /run/ydotoold/socket ]; do
        ${pkgs.coreutils}/bin/sleep 0.1
        _i=$((_i + 1))
      done
      # 让 ydotoold 完成 listen()，避免 socket 文件已存在但还没监听。
      ${pkgs.coreutils}/bin/sleep 0.2
      exec ${aohgPkgs.mouselook}/bin/mouselook daemon
    '';
    depends-on = [ "dbus-setenv" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  # 会话侧健康检查。以普通进程启动，因此绝不会阻塞登录：
  # 它先睡够时间，等合成器和 shell 起来，
  # 然后写入 $XDG_RUNTIME_DIR/dinit-health.log。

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

  # NixOS 依赖 systemd-logind 将会话标记为活动；这里由 elogind
  # 做同样的事。授予 networkmanager 组与它在 NixOS 上
  # 相同的有效访问权限。

  services.udev.packages = [
    (pkgs.writeTextDir "etc/udev/rules.d/99-uinput.rules" ''
      KERNEL=="uinput", GROUP="input", MODE="0660", TAG+="uaccess"
    '')
    # Steam Controller / Vive / 其他受支持的手柄（hardware.steam-hardware）
    pkgs.steam-devices-udev-rules
  ];

  environment.systemPackages = with pkgs; [
    fcitx5
    fcitx5-gtk
    qt6Packages.fcitx5-configtool
    fcitx5Rime
    rime-ice
  ];
}
