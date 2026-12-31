# TB321FU：Niri 会话。
{ config, lib, pkgs, ... }:
let
  niri = pkgs.niri.override {
    withDinit = true;
    withSystemd = false;
  };

  sessionDependencies =
    [ "graphical.target" ]
    ++ lib.optional (config.dinit.userServices ? noctalia) "noctalia"
    ++ lib.optional (config.dinit.userServices ? fcitx5) "fcitx5"
    ++ lib.optional (config.dinit.userServices ? pipewire) "pipewire"
    ++ lib.optional (config.dinit.userServices ? wireplumber) "wireplumber"
    ++ lib.optional (config.dinit.userServices ? pipewire-pulse) "pipewire-pulse";
in
{
  environment.systemPackages = [ niri ];
  services.displayManager.sessionPackages = [ niri ];

  xdg.portal.config.niri = {
    default = [ "gnome" "gtk" ];
    "org.freedesktop.impl.portal.Access" = [ "gtk" ];
    "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
    "org.freedesktop.impl.portal.Notification" = [ "gtk" ];
    "org.freedesktop.impl.portal.Secret" = [ "gnome-keyring" ];
  };
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gnome ];

  aohg.home.xdg.config.files."niri/config.kdl".source = ./niri/config.kdl;

  dinit.userServices.niri = {
    type = "process";
    command = "${niri}/bin/niri --session";
    restart = false;
    "working-dir" = "$HOME";
    "ready-notification" = "pipevar:NOTIFY_FD";
    logfile = "$HOME/.local/share/niri/niri.log";
    depends-on = [ "dbus" ];
    boot = false;
  };

  dinit.userServices."niri.target" = {
    type = "internal";
    restart = false;
    depends-on = [ "niri" ];
    waits-for = sessionDependencies;
    boot = false;
  };
}
