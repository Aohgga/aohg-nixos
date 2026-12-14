# dinit 版 programs.noctalia：上游模块依赖 systemd，这里只保留 enable/package
# 并接到 dinit 用户服务。
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.noctalia;
in
{
  options.programs.noctalia = {
    enable = lib.mkEnableOption "Noctalia, a Wayland desktop shell";
    package = lib.mkPackageOption pkgs "noctalia" { };
  };

  config = lib.mkIf cfg.enable {
    dinit.noctalia.enable = true;
    dinit.noctalia.package = cfg.package;
    environment.systemPackages = [ cfg.package ];
  };
}
