# 官方 qtengine 上游 NixOS 模块的 dinit 版本：选项来自上游 nix/options.nix，
# 包使用 nixpkgs.qtengine（仅 Qt6）。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.qtengine;
  configFormat = pkgs.formats.json { };
in
{
  options.programs.qtengine = import ./qtengine-options.nix { inherit lib configFormat; };

  config = lib.mkIf cfg.enable {
    qt.enable = true;
    environment.variables.QT_QPA_PLATFORMTHEME = "qtengine";
    environment.systemPackages = [ pkgs.qtengine ];
    environment.etc."xdg/qtengine/config.json".source = lib.mkIf (cfg.config != { }) (
      configFormat.generate "qtengine-config.json" cfg.config
    );
  };
}
