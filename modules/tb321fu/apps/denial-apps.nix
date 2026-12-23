{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.tb321fu.apps.denialApps;
in
{
  options.tb321fu.apps.denialApps.enable = lib.mkEnableOption "Denial 的四个 Phonewave 应用";

  config = lib.mkIf cfg.enable (
    import ./denial-apps-dinit.nix {
      inherit pkgs;
    }
  );
}
