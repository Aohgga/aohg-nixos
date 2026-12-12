{
  greeterCommand,
  pkgs,
  ...
}:
{
  environment.etc."noctalia-greeter/greeter.toml".text = ''
    [cursor]
    theme = "Bibata-Modern-Ice"
    size = 20
    path = "${pkgs.bibata-cursors}"

    [output]
    refresh_rate = "DP-1:119.880; eDP-1:165.003"

    [session]
    default = "umbriel"

    [user]
    default = "aohg"
  '';

  services.greetd.enable = true;
  services.greetd.settings.terminal = {
    vt = 1;
    switch = true;
  };
  services.greetd.settings.default_session = {
    command = "${greeterCommand}";
    user = "greeter";
  };

  services.getty.enable = true;
  # tty1 留给 greetd（services.greetd.settings.terminal.vt = 1），
  # 不再在上面起一个 getty 登录提示。
  services.getty.ttys = [
    "tty2"
    "tty3"
    "tty4"
    "tty5"
    "tty6"
  ];
    aohg.persistence.system.directories = [
      "/var/lib/noctalia-greeter"
    ];
}
