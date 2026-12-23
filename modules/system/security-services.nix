# rtkit 与 gnome-keyring 的共享开关。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.security;
in
{
  options.aohg.security = {
    rtkit.enable = lib.mkEnableOption "rtkit";
    gnome-keyring.enable = lib.mkEnableOption "gnome-keyring";
  };

  config =
    {
      services.rtkit.enable = cfg.rtkit.enable;
      programs.gnome-keyring.enable = cfg.gnome-keyring.enable;
    };
}
