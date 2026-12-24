{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.tb321fu.desktop.umbriel;
in
{
  imports = [ ../../programs/wayland/noctalia.nix ];

  options.tb321fu.desktop.umbriel.enable = lib.mkEnableOption "UMBRIEL/Noctalia 桌面和点文件初始化";

  config = lib.mkIf cfg.enable (
    import ./tb321fu-umbriel-dinit.nix {
      inherit pkgs;
    }
  );
}
