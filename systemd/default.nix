# 依赖由 .tack 钉住（`tack update` 维护），输出见 outputs.nix。
#
# 用法：
#   nixos-rebuild switch --file default.nix --attr nixosConfigurations.Mech
#   nix build -f default.nix nixosConfigurations.Mech.config.system.build.toplevel
let
  inputs = (import ./.tack) { };
in
import ./outputs.nix inputs
