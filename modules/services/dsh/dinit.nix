# dinit 树的 dsh 包：TUI 与 dsh-web 服务共用同一包。
{ pkgs, ... }:
let
  dshSrc = (import ../../../.tack)."deepseek-harness".outPath;
  dshPkg = import ../../../pkgs/dsh { inherit pkgs; };
in
{
  environment.systemPackages = [ dshPkg ];

  _module.args = {
    inherit dshSrc dshPkg;
  };
}
