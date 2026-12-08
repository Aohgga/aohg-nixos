# Legion 主机：desktop/display-manager.nix
{
  lib,
  aohgPkgs,
  greeterCommand,
  ...
}:
{
  environment.etc."noctalia-greeter/greeter.toml".text = ''
    [cursor]
    theme = "miku-cursor-linux"
    size = 24
    path = "${aohgPkgs.miku-cursors}"

    [output]
    refresh_rate = "DP-1:59.997; eDP-1:60.164"

    [session]
    default = "umbriel"

    [user]
    default = "aohg"
  '';

  services.greetd.enable = true;
  # 将 greeter 固定到 tty1：测试时 "next" 会选到 tty2，
  # 而控制台通常查看的并不是那个 VT

  services.greetd.settings.terminal = {
    vt = 1;
    switch = true;
  };

  services.greetd.settings.default_session = {
    # 图形登录器：自带 wlroots 合成器，然后通过 greetd 启动
    # `umbriel` 会话
    command = "${greeterCommand}";
    user = "greeter";
  };

  # tty2..tty3 上开两个文本控制台；greetd 保留 tty1（见上），因此
  # Ctrl+Alt+F1 是图形会话，F2..F3 是登录终端。六个 VT 会让
  # dinit 服务数量超出需要（Artix 风格的系统通常更少）。

  services.getty.enable = true;

  services.getty.ttys = lib.mkDefault [
    "tty2"
    "tty3"
  ];

  # Umbriel 自己的 dinit 用户服务；start-umbriel 会接上 turnstiled
  # 生成的用户管理器。
    aohg.persistence.system.directories = [
      "/var/lib/noctalia-greeter"
    ];
}
