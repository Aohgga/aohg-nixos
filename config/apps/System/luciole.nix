# luciole：文件选择器 portal 后端（共享）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.luciole ];
  aohg.portal.portals = [ pkgs.luciole ];
  aohg.portal.fileChooser = "luciole";

  aohg.persistence.home.directories = [
    ".config/luciole"
    ".local/state/luciole"
  ];
}
