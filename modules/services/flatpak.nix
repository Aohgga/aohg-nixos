# flatpak 声明式配置的共享选项；执行机制由 dinit 任务完成。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.flatpak;
  script = import ./flatpak-script.nix { inherit config lib pkgs; };
in
{
  imports = [ ./flatpak-dinit.nix ];

  options.services.flatpak = {
    remotes = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            name = lib.mkOption {
              type = lib.types.str;
              default = "flathub";
            };
            location = lib.mkOption { type = lib.types.str; };
            gpg-import = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
            };
            args = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
            };
          };
        }
      );
      default = [ ];
    };
    overrides = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "flatpak overrides；兼容旧的 overrides.global 和新的 overrides.settings.global。";
    };
    uninstallUnmanaged = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    update.onActivation = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      dinit.tasks.flatpak-remotes = {
        command = script;
        depends-on = [
          "local-fs"
          "dbusd"
          "polkitd"
        ];
        waits-for = [
          "NetworkManager"
          "mihomo"
        ];
        "log-type" = "buffer";
      };
    })
    (lib.mkIf cfg.enable {
      aohg.persistence.home.directories = [
        ".local/share/flatpak"
        ".var"
      ];
      aohg.persistence.system.directories = [ "/var/lib/flatpak" ];
    })
  ];
}
