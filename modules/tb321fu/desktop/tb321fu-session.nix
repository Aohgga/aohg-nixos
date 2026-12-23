{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.tb321fu.desktop.session;
in
{
  options.tb321fu.desktop.session.enable = lib.mkEnableOption "greetd + UMBRIEL 登录会话";

  config = lib.mkIf cfg.enable (
    import ./tb321fu-session-dinit.nix {
      inherit config lib pkgs;
    }
  );
}
