# SPDX-License-Identifier: GPL-3.0-or-later
# NixOS integration for Denial, adapted from denialwm/denial's
# nix/module.nix (GPL-3.0-or-later). Unlike upstream, the package is the
# aarch64 Arch package repacked in pkgs/denial.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.denial;
in
{
  options.programs.denial = {
    enable = lib.mkEnableOption "Denial, a Flutter-native Wayland compositor";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.denial;
      defaultText = lib.literalExpression "tb321fu pkgs.denial";
      description = "Denial package to install.";
    };

    polkitAgent.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to run a PolicyKit authentication agent in Denial sessions.";
    };

    polkitAgent.command = lib.mkOption {
      type = lib.types.str;
      default = "${cfg.package}/bin/denial-polkit-agent";
      defaultText = lib.literalExpression ''"''${config.programs.denial.package}/bin/denial-polkit-agent"'';
      description = "Absolute command used for the PolicyKit authentication agent.";
    };

    ddc.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable I2C device access for Denial's DDC monitor controls.";
    };
  };

  config = lib.mkIf cfg.enable (
    import ./denial-dinit.nix {
      inherit config lib pkgs;
    }
  );
}
