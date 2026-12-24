# 官方 programs.umbriel 模块的 dinit 版。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.umbriel;
  pipewireEnabled = (config.services ? pipewire) && (config.services.pipewire.enable or false);
  pipewirePulseEnabled = pipewireEnabled && (config.services.pipewire.pulse.enable or false);
  pipewireSystemWide = pipewireEnabled && (config.services.pipewire.systemWide or false);
  pipewireUserEnabled = pipewireEnabled && !pipewireSystemWide;
  pipewirePulseUserEnabled = pipewirePulseEnabled && !pipewireSystemWide;
  wireplumberEnabled =
    pipewireEnabled && (config.services.pipewire.wireplumber.enable or true);
  wireplumberUserEnabled = wireplumberEnabled && !pipewireSystemWide;
  fcitx5Enabled = config.dinit.userServices ? fcitx5;
in
{
  options.programs.umbriel = {
    enable = lib.mkEnableOption "Umbriel, a Wayland compositor built on wlroots and SceneFX";
    package = lib.mkPackageOption pkgs "umbriel" { };
    portalPackage = lib.mkPackageOption pkgs "xdg-desktop-portal-umbriel" { };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
    environment.pathsToLink = [ "/share/umbriel/effects" ];
    services.displayManager.sessionPackages = [ cfg.package ];

    programs.dconf.enable = lib.mkDefault true;
    security.polkit.enable = true;

    dinit.userDirs = [ ".config/dinit.d/umbriel-session.d" ];

    xdg.portal.enable = lib.mkDefault true;
    xdg.portal.extraPortals = [ cfg.portalPackage ];
    xdg.portal.configPackages = [ cfg.portalPackage ];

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
        depends-on = [ "umbriel" ] ++ lib.optionals pipewireUserEnabled [ "pipewire" ];
        waits-for =
          (lib.optional wireplumberUserEnabled "wireplumber")
          ++ lib.optional pipewirePulseUserEnabled "pipewire-pulse"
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
