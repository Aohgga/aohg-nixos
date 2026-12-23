# Umbriel：由本模块提供 dinit 用户服务和 portal 适配。
{ ... }:
{
  imports = [
        (
          {
            config,
            lib,
            pkgs,
            ...
          }:
          let
            cfg = config.programs.umbriel;
            pipewireEnabled = (config.programs ? pipewire) && (config.programs.pipewire.enable or false);
            fcitx5Enabled = config.dinit.userServices ? fcitx5;
          in
          {
            options.programs.umbriel = {
              enable = lib.mkEnableOption "Umbriel, a Wayland compositor built on wlroots and SceneFX";
              package = lib.mkPackageOption pkgs "umbriel" { };
              portalPackage = lib.mkPackageOption pkgs "xdg-desktop-portal-umbriel" { };
              dinit-health.enable = lib.mkEnableOption "dinit health checks for umbriel";
            };

            config = lib.mkIf cfg.enable {
              environment.systemPackages = [
                cfg.package
                # 媒体键按键会调用 playerctl。
                pkgs.playerctl
              ];
              environment.pathsToLink = [ "/share/wayland-sessions" ];
              dinit.userDirs = [ ".config/dinit.d/umbriel-session.d" ];

              services.dinit-health = lib.mkIf cfg.dinit-health.enable {
                userServicesNotInDenial = [ "umbriel" ];
                extraChecks = ''
                  if [ -e /etc/xdg/xdg-desktop-portal/umbriel-portals.conf ]; then ok "luciole portal config"; else bad "luciole portal config"; fi
                '';
              };
              xdg.portal.enable = lib.mkDefault true;
              xdg.portal.portals = [ cfg.portalPackage ];

              dinit.userServices = {
                umbriel = {
                  type = "triggered";
                  restart = false;
                  "log-type" = "buffer";
                  depends-on = [
                    "dbus"
                    "dbus-setenv"
                  ];
                  boot = false;
                };

                umbriel-session = {
                  type = "internal";
                  restart = false;
                  depends-on = [ "umbriel" ] ++ lib.optionals pipewireEnabled [ "pipewire" ];
                  waits-for =
                    lib.optionals pipewireEnabled [
                      "wireplumber"
                      "pipewire-pulse"
                    ]
                    ++ lib.optional fcitx5Enabled "fcitx5"
                    ++ lib.optional
                      (
                        config.programs ? noctalia
                        && (config.programs.noctalia.dinit.enable or false)
                      )
                      "noctalia";
                  "waits-for.d" = "$HOME/.config/dinit.d/umbriel-session.d";
                  boot = false;
                };
              };
            };
          }
        )
      ];
}
