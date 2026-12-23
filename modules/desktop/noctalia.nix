# Noctalia：程序包与服务启用的公共接口；由 dinit 启动。
{ lib, ... }:
{
  imports = [
        (
          {
            config,
            lib,
            pkgs,
            ...
          }:
          {
            options.programs.noctalia = {
              enable = lib.mkEnableOption "Noctalia, a Wayland desktop shell";
              package = lib.mkPackageOption pkgs "noctalia" { };
              dinit.enable = lib.mkEnableOption "Noctalia dinit user service";
              dinit-health.enable = lib.mkEnableOption "dinit health check for noctalia";
            };

            config = lib.mkIf config.programs.noctalia.enable {
              environment.systemPackages = [
                config.programs.noctalia.package
                # 歌词组件运行时调用。
                pkgs.playerctl
                pkgs.python3
              ];
              dinit.userServices.noctalia = lib.mkIf config.programs.noctalia.dinit.enable {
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
                  exec ${config.programs.noctalia.package}/bin/noctalia
                '';
                "working-dir" = "$HOME";
                depends-on =
                  [ "dbus-setenv" ]
                  ++ lib.optional
                    (config.programs ? umbriel && (config.programs.umbriel.enable or false))
                    "umbriel";
                restart = true;
                "restart-delay" = 1;
                "log-type" = "file";
                logfile = "$HOME/.noctalia-dinit.log";
                boot = false;
              };
              services.dinit-health = lib.mkIf config.programs.noctalia.dinit.enable {
                userServicesNotInDenial = lib.mkIf config.programs.noctalia.dinit-health.enable [ "noctalia" ];
              };
            };
          }
        )
      ];
}
