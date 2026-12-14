# Legion：系统光标包与 Terminess 字体（旧 systemd 配置里
# hosts/Legion/config/desktop/cursors.nix + 字体包声明）。
# Mech 不用这两样：会话光标是 Bibata，等宽字体是 Maple Mono。
{ aohgPkgs, lib, pkgs, ... }:
{
  environment.systemPackages = [
    aohgPkgs.miku-cursors
    pkgs.nerd-fonts.terminess-ttf
  ];

  environment.variables.XCURSOR_THEME = lib.mkForce "miku-cursor-linux";
}
