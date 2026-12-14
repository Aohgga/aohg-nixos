{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.programs.plymouth;

  format = pkgs.formats.ini { };

  configFile = format.generate "plymouthd.conf" cfg.settings;
in
{
  disabledModules = [ ./default-import-shim.nix ];

  options.programs.plymouth = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [plymouth](${pkgs.plymouth.meta.homepage}).
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      # Do not override `systemdSupport = false`: nixpkgs ties *udev* support
      # to it ("-Dudev=enabled/disabled"), and without udev plymouth's device
      # manager falls back to the device that exists at startup
      # (simpledrm) and never follows hotplug -- the splash then freezes on
      # screen when the real KMS driver takes the device over.  The compile
      # time systemd *integration* is inert here: its code paths are guarded
      # by `--attach-to-session`, which this system does not use.
      default = (pkgs.plymouth.overrideAttrs (o: {
        mesonFlags = o.mesonFlags ++ [
          "-Druntime-plugins=false"
        ];
      }));
      defaultText = lib.literalExpression "pkgs.plymouth";
      description = ''
        The package to use for `plymouth`.
      '';
    };

    debug = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable debug logging.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;

        options.Daemon = {
          Theme = lib.mkOption {
            type = lib.types.str;
            # upstream plymouth default (see plymouthd.defaults)
            default = "spinner";
            description = ''
              The name of the `plymouth` theme to use. Must match the directory name
              of the theme within the theme package specified by {option}`programs.plymouth.theme`.
            '';
          };
        };
      };
      default = { };
      description = ''
        `plymouthd` configuration. See {manpage}`plymouthd(8)`
        for additional details.
      '';
    };

    font = lib.mkOption {
      type = lib.types.path;
      default = "${pkgs.dejavu_fonts.minimal}/share/fonts/truetype/DejaVuSans.ttf";
      defaultText = lib.literalExpression ''"''${pkgs.dejavu_fonts.minimal}/share/fonts/truetype/DejaVuSans.ttf"'';
      description = ''
        Font file made available for displaying text on the splash screen.
      '';
    };

    theme = lib.mkOption {
      type = lib.types.package;
      # the upstream themes shipped with plymouth (bgrt, spinner, glow, ...)
      default = pkgs.plymouth;
      defaultText = lib.literalExpression "pkgs.plymouth";
      description = ''
        The package containing a `plymouth` theme.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # The scripted dinit initrd does not ship plymouth; the daemon is started
    # from stage 2 instead, so it needs the same config outside the initrd.
    environment.etc."plymouth/plymouthd.conf".source = configFile;
    environment.systemPackages = [
      cfg.package
      cfg.theme
    ];

    boot.kernelParams = [
      "splash"
    ]
    ++ lib.optionals cfg.debug [ "plymouth.debug" ];

    programs.plymouth.settings = {
      Daemon = {
        ShowDelay = 0;
        DeviceTimeout = 8;
        ThemeDir = "${cfg.theme}/share/plymouth/themes";
      };
    };

    boot.initrd = {
      path = [ cfg.package ];

      contents = [
        {
          # mark this as an initramfs so plymouth keeps running across switch-root
          target = "/etc/initrd-release";
          source = pkgs.writeText "initrd-release" "DINIT_INITRD=1\n"; # TODO: generate a proper initrd-release, depends on generating a proper /etc/os-release
        }
        {
          target = "/etc/plymouth/plymouthd.conf";
          source = configFile;
        }
        {
          target = "/etc/plymouth/plymouthd.defaults";
          source = "${cfg.package}/share/plymouth/plymouthd.defaults";
        }
        {
          target = "/etc/plymouth/fonts/${builtins.baseNameOf cfg.font}";
          source = cfg.font;
        }
        {
          target = "/etc/fonts/fonts.conf";
          source = pkgs.writeText "fonts.conf" ''
            <?xml version="1.0"?>
            <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
            <fontconfig>
                <dir>/etc/plymouth/fonts</dir>
            </fontconfig>
          '';
        }
        { source = cfg.theme; }
        { source = "${cfg.package}/lib/plymouth"; }
      ];
    };
  };
}
