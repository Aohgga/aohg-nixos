# Entry point mirroring the aohg-nixos repository: the pins come from `.tack`
# (maintained with `tack update`) and the outputs are described in outputs.nix.
#
#   nix build -f ./default.nix packages.x86_64-linux.legion
#   nix build -f ./default.nix nixosConfigurations.Legion.config.system.build.toplevel
#
# The dinit-specific build entry stays `./profiles/system.nix -A bootFiles`
# (that is what `nrs` calls).
let
  inputs = import ../.tack;
in
import ./outputs.nix inputs
