{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.getty;
  # ESC byte via JSON's \u escape
  esc = builtins.fromJSON ''"\u001b"'';
in
{
  options.services.getty = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to enable `getty`.
      '';
    };

    package = lib.mkOption {
      type = with lib.types; nullOr package;
      default = null;
      description = ''
        The package to use for `getty`.
      '';
      example = lib.literalExpression ''
        pkgs.util-linux // {
          mainProgram = "agetty";
        };
      '';
    };

    extraArgs = lib.mkOption {
      type = with lib.types; listOf str;
      default = [ ];
      description = ''
        Additional arguments to pass to {option}`services.getty.package`.
      '';
    };

    autologinUser = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Username to automatically log in.";
    };

    autologinOnce = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Only automatically log in on tty1 once per boot.";
    };

    loginProgram = lib.mkOption {
      type = lib.types.path;
      default = "${config.programs.shadow.package}/bin/login";
      description = "Login program executed by agetty.";
    };

    loginOptions = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Login options passed to agetty.";
    };

    greetingLine = lib.mkOption {
      type = lib.types.str;
      default = ''<<< Welcome to NixOS >>>'';
      description = "Welcome line printed by agetty.";
    };

    helpLine = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Help line printed below the welcome line.";
    };

    ttys = lib.mkOption {
      type = with lib.types; listOf str;
      default = [
        "tty1"
        "tty2"
        "tty3"
        "tty4"
        "tty5"
        "tty6"
      ];
      description = ''
        The list of tty devices on which to start a login prompt.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.etc.issue = lib.mkDefault {
      text = ''

        ${esc}[1;32m${cfg.greetingLine}${esc}[0m
        ${cfg.helpLine}

      '';
    };

  };
}
