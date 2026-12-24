# 官方 NixOS qt 模块的最小 dinit 版本，只保留 qtengine 所需的 Qt6 路径。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.qt;
in
{
  options.qt.enable = lib.mkEnableOption "Qt configuration for qtengine";

  config = lib.mkIf cfg.enable {
    environment.pathsToLink = [ "/share/color-schemes" ];

    environment.profileRelativeSessionVariables = {
      QT_PLUGIN_PATH = [ "/${pkgs.qt6.qtbase.qtPluginPrefix}" ];
      QML2_IMPORT_PATH = [ "/${pkgs.qt6.qtbase.qtQmlPrefix}" ];
    };
  };
}
