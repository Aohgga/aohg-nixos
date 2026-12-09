# Mech 中无需额外配置的应用包。
# dsh 的服务定义在框架模块 services.dsh-web，这里提供它的包。
{ pkgs, ... }:
let
  dshSrc = (import ../../../.tack)."deepseek-harness".outPath;

  dshPkg = (pkgs.extend (import (dshSrc + "/overlays/default.nix"))).dsh.dsh;
in
{
  # dsh TUI 和 dsh-web 服务共用同一个包；之前只装进服务，PATH 里
  # 没有 dsh 命令。
  environment.systemPackages = [ dshPkg ];

  _module.args = {
    inherit dshSrc dshPkg;
  };
}
