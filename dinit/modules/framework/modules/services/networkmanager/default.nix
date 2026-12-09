{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.networkmanager;

  format = pkgs.formats.ini { };

  packages = [
    cfg.package
    pkgs.wpa_supplicant
  ];

  udevApi =
    if (config.services.gardendevd or { enable = false; }).enable then
      pkgs.libudev-garden
    else if config.services.mdevd.enable || (config.services.keventd or { enable = false; }).enable then
      pkgs.libudev-zero
    else
      null;
in
{
  options.services.networkmanager = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [networkmanager](${pkgs.networkmanager.meta.homepage}) as a system service.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.networkmanager.override (
        lib.optionalAttrs (udevApi != null) {
          withSystemd = false;
          udev = udevApi;
        }
      );
      defaultText = lib.literalExpression "pkgs.networkmanager";
      description = ''
        The package to use for `networkmanager`.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;
        options = {
          main.rc-manager = lib.mkOption {
            type = lib.types.enum [
              "auto"
              "file"
              "netconfig"
              "none"
              "resolvconf"
              "symlink"
              "unmanaged"
            ];
            default = "symlink";
            description = ''
              Set the `resolv.conf` management mode.
            '';
          };
        };
      };
      default = { };
      description = ''
        `networkmanager` configuration. See {manpage}`NetworkManager.conf(5)`
        for additional details.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.networkmanager.settings.main = lib.optionalAttrs config.programs.resolvconf.enable {
      # nixpkgs builds NetworkManager with a hardcoded resolvconf path, so the
      # default rc-manager=auto always selects resolvconf, even when nothing
      # has set it up, silently dropping DNS updates.
      rc-manager = lib.mkDefault "resolvconf";
    };

    boot.kernelModules = [
      "ctr"
    ];

    # NetworkManager 的 Wi-Fi 后端是 wpa_supplicant：它必须作为独立进程运行，
    # 并通过 D-Bus（fi.w1.wpa_supplicant1）暴露给 NM。NixOS 里这件事由
    # networking.wireless 模块负责；dinit 框架没有移植它，结果 NM 起来了但
    # 无线接口一直 unavailable，nmcli 扫描不到任何网络。
    # 这里按 NM 的 dbusControlled 模式起一个实例：不绑定接口（由 NM 通过
    # D-Bus 添加），-u 打开 D-Bus 接口。
    environment.etc."wpa_supplicant/imperative.conf".text = "";
    dinit.tmpfiles.rules = [
      "d /run/wpa_supplicant 0755 root root -"
    ];
    dinit.services.wpa_supplicant = {
      type = "process";
      command = "${pkgs.wpa_supplicant}/sbin/wpa_supplicant -u -Dnl80211 -c /etc/wpa_supplicant/imperative.conf -s";
      depends-on = [
        "tmpfiles"
        "dbusd"
      ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    environment.systemPackages = packages;
    environment.etc."NetworkManager/conf.d/00-nixos.conf".source =
      format.generate "00-nixos.conf" cfg.settings;

    # NM 自带的 cloud-setup dispatcher 在非 systemd 环境里调用 systemctl，
    # 每次联网都会往 dbusd 日志里刷 "systemctl: command not found"；
    # 用同名的空脚本覆盖掉。
    environment.etc."NetworkManager/dispatcher.d/90-nm-cloud-setup.sh".source =
      pkgs.writeShellScript "no-nm-cloud-setup" "exit 0";
    environment.etc."NetworkManager/dispatcher.d/pre-up.d/90-nm-cloud-setup.sh".source =
      pkgs.writeShellScript "no-nm-cloud-setup-pre" "exit 0";

    services.dbus.enable = true;
    services.dbus.packages = packages;
    services.udev.packages = packages;

    dinit.legacy.services.network-manager = {
      description = "network manager service";
      conditions = [
        "service/dbus/ready"
      ]
      ++ lib.optionals config.services.polkit.enable [ "service/polkit/ready" ];
      command = "${cfg.package}/bin/NetworkManager -n";

      reload-triggers = [
        config.environment.etc."NetworkManager/conf.d/00-nixos.conf".source
      ];
    };

    users.groups = {
      networkmanager.gid = config.ids.gids.networkmanager;
    };
  };
}
