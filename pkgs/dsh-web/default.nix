{ pkgs }:
let
  inputs = import ../../npins;
  # Use the nixpkgs revision of deepseek-harness/flake.lock so the upstream
  # dsh-web preset is substituted from deepseek-harness-nix.cachix.org.
  dshNixpkgs = import inputs.nixpkgs-dsh { system = pkgs.stdenv.hostPlatform.system; };
  dshPkgs = dshNixpkgs.extend (import (inputs.deepseek-harness.outPath + "/overlays/default.nix"));
in
dshPkgs.dsh.presets.web
