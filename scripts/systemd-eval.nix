# 标准 NixOS 对当前已迁移配置的求值检查（不使用 dinit framework）。
# 只覆盖不依赖 dinit/上游不存在选项的配置；aohg.home / aohg.persistence 是允许的例外。
let
  inputs = import ../npins;
  eval = import "${inputs.nixpkgs.outPath}/nixos/lib/eval-config.nix";

  allowedExceptions = { lib, ... }: {
    options.aohg.home = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
      };
      primaryUser = lib.mkOption {
        type = lib.types.str;
        default = "aohg";
      };
      users = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
      };
    };

    options.aohg.persistence = {
      home = {
        root = lib.mkOption {
          type = lib.types.str;
          default = "/persistent/home/aohg";
        };
        directories = lib.mkOption {
          type = lib.types.listOf lib.types.anything;
          default = [ ];
        };
        files = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = { };
        };
      };
      system = {
        root = lib.mkOption {
          type = lib.types.str;
          default = "/persistent";
        };
        directories = lib.mkOption {
          type = lib.types.listOf lib.types.anything;
          default = [ ];
        };
        files = lib.mkOption {
          type = lib.types.attrsOf lib.types.anything;
          default = { };
        };
      };
    };
  };

  system = eval {
    system = "x86_64-linux";
    modules = [
      allowedExceptions
      {
        system.stateVersion = "25.11";
        nixpkgs.config.allowUnfree = true;
        fileSystems."/" = {
          device = "/dev/sda1";
          fsType = "ext4";
        };
        boot.loader.grub.device = "nodev";
      }

      (import ../config/system/nix/default.nix)
      (import ../config/system/logging/default.nix)
      (import ../config/system/users/default.nix)
      (import ../config/system/ssh/default.nix)
      (import ../config/system/locale/default.nix)
      (import ../config/system/time/default.nix)
      (import ../config/system/services/default.nix)

      (import ../hosts/Legion/hardware/audio.nix)
      (import ../hosts/Legion/hardware/power.nix)
      (import ../hosts/Legion/hardware/bluetooth.nix)
      (import ../hosts/Legion/system/jellyfin.nix)

      (import ../hosts/Mech/hardware/audio.nix)
      (import ../hosts/Mech/hardware/power.nix)
      (import ../hosts/Mech/hardware/bluetooth.nix)
      (import ../hosts/Mech/hardware/lact.nix)
      (import ../hosts/Mech/hardware/virtualbox.nix)

      (import ../config/apps/Game/steam.nix)
      (import ../config/desktop/ydotool.nix)
      (import ../config/desktop/input/input-method.nix)
      (import ../config/system/network/policy.nix)
    ];
  };
in
system.config.system.build.toplevel.drvPath
