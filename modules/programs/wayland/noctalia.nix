# 官方 programs.noctalia 模块的 dinit 版。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.noctalia;
in
{
  options.programs.noctalia = {
    enable = lib.mkEnableOption "noctalia, a sleek and customizable desktop shell for Wayland";

    package = lib.mkPackageOption pkgs "noctalia" { };

    dinit = {
      enable = lib.mkEnableOption "a dinit user service for noctalia";

      target = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "graphical.target";
        description = "Optional dinit user target that the noctalia service depends on.";
      };
    };

    recommendedServices.enable = lib.mkEnableOption "the services used by noctalia's integrations, namely NetworkManager, bluetooth, UPower and a power profile daemon";
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        environment.systemPackages = [ cfg.package ];

        xdg.sounds.enable = true;

        dinit.userServices.noctalia = lib.mkIf cfg.dinit.enable {
          type = "process";
          command = pkgs.writeShellScript "dinit-noctalia-start" ''
            export WAYLAND_DISPLAY="''${WAYLAND_DISPLAY:-wayland-0}"
            export DISPLAY="''${DISPLAY:-:0}"
            _i=0
            while [ "$_i" -lt 100 ]; do
              [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && break
              ${pkgs.coreutils}/bin/sleep 0.1
              _i=$((_i + 1))
            done
            exec ${cfg.package}/bin/noctalia
          '';
          "working-dir" = "$HOME";
          depends-on =
            [ "dbus-setenv" ]
            ++ lib.optional (cfg.dinit.target != null) cfg.dinit.target
            ++ lib.optional
              (config.programs ? umbriel && (config.programs.umbriel.enable or false))
              "umbriel";
          restart = "on-failure";
          "restart-delay" = 1;
          "log-type" = "file";
          logfile = "$HOME/.local/state/dinit/noctalia.log";
          boot = false;
        };
      }

      (lib.mkIf cfg.recommendedServices.enable {
        networking.networkmanager.enable = lib.mkDefault true;
        hardware.bluetooth.enable = lib.mkDefault true;
        services.upower.enable = lib.mkDefault true;
        services.power-profiles-daemon.enable = lib.mkDefault true;
      })
    ]
  );
}
