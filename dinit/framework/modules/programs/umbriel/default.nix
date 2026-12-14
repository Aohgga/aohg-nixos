# dinit 版 programs.umbriel：上游模块依赖 systemd，这里保留 enable/package/
# portalPackage 选项，并接到 dinit 用户服务和 XDG portal。
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.umbriel;
in
{
  options.programs.umbriel = {
    enable = lib.mkEnableOption "Umbriel, a Wayland compositor built on wlroots and SceneFX";
    package = lib.mkPackageOption pkgs "umbriel" { };
    portalPackage = lib.mkPackageOption pkgs "xdg-desktop-portal-umbriel" { };
  };

  config = lib.mkIf cfg.enable {
    dinit.umbriel.enable = true;
    dinit.umbriel.package = cfg.package;
    xdg.portal.enable = lib.mkDefault true;
    xdg.portal.portals = [ cfg.portalPackage ];
  };
}
