{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.tb321fu.apps.steam;
in
{
  options.tb321fu.apps.steam.enable = lib.mkEnableOption "ARM64 Steam 和 FEX guest root 下载";

  config = lib.mkIf cfg.enable (
    import ./tb321fu-steam-dinit.nix {
      inherit config lib pkgs;
    }
  );
}
