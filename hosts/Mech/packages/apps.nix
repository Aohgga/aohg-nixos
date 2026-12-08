# Mech 中无需额外配置的应用包。
# dsh 的服务定义在 nixos/system/tools/dsh-web.nix，这里提供它的包。
{ pkgs, ... }:
let
  dshSrc = (import ../../../.tack)."deepseek-harness".outPath;

  dshPkg = (pkgs.extend (import (dshSrc + "/overlays/default.nix"))).dsh.dsh;
in
{
  _module.args = {
    inherit dshSrc dshPkg;
  };

  environment.systemPackages = [ ];
}
