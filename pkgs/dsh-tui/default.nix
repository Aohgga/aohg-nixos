{ pkgs }:
let
  inputs = import ../../npins;
  # Keep DSH on the nixpkgs revision of its own flake.lock to hit upstream
  # Cachix outputs; see pkgs/dsh/default.nix.
  dshNixpkgs = import inputs.nixpkgs-dsh { system = pkgs.stdenv.hostPlatform.system; };
  dshPkgs = dshNixpkgs.extend (
    import (inputs.deepseek-harness.outPath + "/overlays/default.nix")
  );
in
dshPkgs.dsh.dsh.withProfiles {
  tui = {
    bundles = [ dshPkgs.dsh.bundles.tui ];
    mode = "mutable";
  };
}
