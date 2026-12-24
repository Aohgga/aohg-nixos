{ config, lib, ... }:
{
  imports = [ ../../services/mouselook.nix ];

  options.tb321fu.desktop.mouselook.enable = lib.mkEnableOption "mouselook 相对鼠标注入器";

  config = lib.mkIf config.tb321fu.desktop.mouselook.enable {
    aohg.services.mouselook = {
      enable = true;
      user = config.aohg.home.primaryUser;
    };
  };
}
