{ lib, pkgs, ... }:
let
  hjemSrc = (import ../../.tack).hjem.outPath;
in
{
  # hjem-lib is what hjem's own flake modules provide to their submodules.
  _module.args.hjem-lib = import (hjemSrc + "/lib.nix") { inherit lib pkgs; };

  imports = [
    (lib.modules.importApply ./base.nix { inherit hjemSrc; })
  ];
}
