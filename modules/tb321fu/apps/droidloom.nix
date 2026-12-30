# SPDX-License-Identifier: GPL-3.0-or-later
# NixOS integration for Droidloom, adapted from denialwm/droidloom's nixos
# branch (packaging/nixos/module.nix, GPL-3.0-or-later). The package here is
# the aarch64 Arch package set repacked in pkgs/droidloom.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.droidloom;
in
{
  options.programs.droidloom = {
    enable = lib.mkEnableOption "Droidloom, Android applications in native Wayland windows";
    gapps = lib.mkEnableOption "Google apps, chosen before Android first starts";
    microg = lib.mkEnableOption "microG services, chosen before Android first starts";
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable (
      import ./droidloom-dinit.nix {
        inherit config lib pkgs;
      }
    ))
    {
      assertions = [
        {
          assertion = !(cfg.gapps && cfg.microg);
          message = "programs.droidloom.gapps and programs.droidloom.microg cannot both be enabled";
        }
      ];
    }
  ];
}
