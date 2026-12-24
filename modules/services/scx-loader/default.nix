{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.scx-loader;
  settingsFormat = pkgs.formats.toml { };
  configFile = settingsFormat.generate "scx_loader.toml" (
    lib.filterAttrsRecursive (_: v: v != null) cfg.config
  );
  schedulers = builtins.concatMap (
    x: x.passthru.schedulers or (throw "Scheduler package ${x.name} has no passthru.schedulers")
  ) cfg.schedsPackages;
in
{
  options.services.scx-loader = {
    enable = lib.mkEnableOption "SCX-Loader, a daemon to run sched_ext schedulers";

    package = lib.mkPackageOption pkgs "scx-loader" { };

    schedsPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ pkgs.scx.rustscheds ];
      defaultText = lib.literalExpression "[ pkgs.scx.rustscheds ]";
      description = "Packages providing scx schedulers.";
    };

    config = lib.mkOption {
      type = lib.types.submodule {
        freeformType = settingsFormat.type;
        options.default_sched = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "scx_bpfland";
          description = "Default scheduler started by scx_loader.";
        };
      };
      default = { };
      description = "Configuration for scx_loader, written to /etc/scx_loader.toml.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.versionAtLeast config.boot.kernelPackages.kernel.version "6.12";
        message = "SCX is only supported on kernel version 6.12 and above.";
      }
      {
        assertion = cfg.config.default_sched == null || lib.elem cfg.config.default_sched ([ "" ] ++ schedulers);
        message = ''
          Invalid default scheduler: ${toString cfg.config.default_sched}. It must be one of: ${lib.concatStringsSep ", " schedulers}.
        '';
      }
    ];

    environment = {
      systemPackages = [ cfg.package ] ++ cfg.schedsPackages;
      etc."scx_loader.toml".source = configFile;
    };

    services.dbus.packages = [ cfg.package ];
    security.polkit.enable = true;

    dinit.services.scx-loader = {
      type = "process";
      command = pkgs.writeShellScript "scx-loader-start" ''
        _i=0
        while [ "$_i" -lt 100 ]; do
          [ -S /run/dbus/system_bus_socket ] &&
            ${pkgs.dbus}/bin/busctl --system list >/dev/null 2>&1 && break
          ${pkgs.coreutils}/bin/sleep 0.1
          _i=$((_i + 1))
        done
        exec ${cfg.package}/bin/scx_loader -a
      '';
      depends-on = [ "dbusd" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };

    dinit.services.scx-sched = {
      type = "scripted";
      command = pkgs.writeShellScript "scx-sched-start" ''
        # 最多等 5 秒（boot.d 里 dinit 会 waits-for 它，不能拖太久）。
        _i=0
        while [ "$_i" -lt 25 ]; do
          if ${cfg.package}/bin/scxctl restore >/dev/null 2>&1; then
            exit 0
          fi
          ${pkgs.coreutils}/bin/sleep 0.2
          _i=$((_i + 1))
        done
        exit 0
      '';
      depends-on = [ "scx-loader" ];
      restart = false;
      "log-type" = "buffer";
    };
  };
}
