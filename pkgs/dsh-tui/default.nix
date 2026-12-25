{ pkgs }:
let
  dshPkgs = pkgs.extend (
    import ((import ../../npins).deepseek-harness.outPath + "/overlays/default.nix")
  );
in
dshPkgs.dsh.dsh.withProfiles {
  tui = {
    bundles = [ dshPkgs.dsh.bundles.tui ];
    mode = "mutable";
  };
}
