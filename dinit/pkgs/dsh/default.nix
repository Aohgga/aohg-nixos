{ pkgs }:
let
  inputs = import ../../.tack;
  dshSrc = inputs.deepseek-harness.outPath;
  nixkitsSrc = inputs.nixkits.outPath;

  dshPkgs = pkgs.extend (import (dshSrc + "/overlays/default.nix"));
  nixkitsPkgs = pkgs.extend (import (nixkitsSrc + "/overlays/default.nix"));
  shell = nixkitsPkgs.dsh-nixos-shell;
  runtime = dshPkgs.dsh.dsh-runtime;

  shellBundle = dshPkgs.runCommand "dsh-nixos-shell-bundle-${shell.version}" { } ''
    mkdir -p "$out/lib/node_modules/@kihara777" "$out/nix-support"
    cp -r ${shell}/lib/node_modules/@kihara777/dsh-nixos-shell "$out/lib/node_modules/@kihara777/"
    chmod -R u+w "$out"
    pkg="$out/lib/node_modules/@kihara777/dsh-nixos-shell"
    chmod 0755 "$pkg/bin/nixkits-sudo-exec.js"
    ${dshPkgs.jq}/bin/jq '
      . + {dsh: {bundle: {patch: "./nixos-shell.patch.yml"}}}
      | .engines = ((.engines // {}) + {dsh: "${runtime.version}"})
    ' "$pkg/package.json" > "$pkg/package.json.tmp"
    mv "$pkg/package.json.tmp" "$pkg/package.json"
    {
      printf '%s\n' \
        '- insert:' \
        '    - id: nixos-shell' \
        '      name: "@kihara777/dsh-nixos-shell"'
      cat ${shell}/lib/node_modules/@kihara777/dsh-nixos-shell/presets/nixos-mode/preset.patch.yml
    } > "$pkg/nixos-shell.patch.yml"
    printf '{"schema":1,"bundles":[{"name":"@kihara777/dsh-nixos-shell","version":"%s","patch":"./nixos-shell.patch.yml","packageRoot":"%s"}]}\n' \
      "${shell.version}" "$pkg" > "$out/nix-support/dsh-bundles.json"
  '';

  bundles = [
    dshPkgs.dsh.bundles.web-app
    dshPkgs.dsh.bundles.better-sidebar
    dshPkgs.dsh.bundles.context
    dshPkgs.dsh.bundles.usage-stats
    dshPkgs.dsh.bundles.turn-rewind
    dshPkgs.dsh.bundles.agent-teams
    dshPkgs.dsh.bundles.vision-toolkit
    dshPkgs.dsh.bundles.experimental-auto-review
    dshPkgs.dsh.bundles.experimental-plugin-market-bundle
    "dsh-stack@^0.3.3"
    shellBundle
  ];
in
dshPkgs.dsh.dsh.withProfiles {
  aohg = {
    inherit bundles;
    mode = "mutable";
  };
}
