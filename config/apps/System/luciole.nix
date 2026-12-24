# luciole：文件选择器 portal 后端（共享）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.luciole ];
  xdg.portal.extraPortals = [ pkgs.luciole ];
  xdg.portal.config = {
    common."org.freedesktop.impl.portal.FileChooser" = [ "luciole" ];
    umbriel."org.freedesktop.impl.portal.FileChooser" = [ "luciole" ];
  };

  aohg.persistence.home.directories = [
    ".config/luciole"
    ".local/state/luciole"
  ];
}
