# 本地 qtengine 模块：选项与原来 qtengine flake 保持兼容，包改用 nixpkgs.qtengine，
# 因此 systemd 和 dinit 两棵树都可以直接导入。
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
    environment.variables.QT_QPA_PLATFORMTHEME = "qtengine";
    environment.systemPackages = [ pkgs.qtengine ];
    environment.etc."xdg/qtengine/config.json".source = lib.mkIf (cfg.config != { }) (
      configFormat.generate "qtengine-config.json" cfg.config
    );
  };
}
