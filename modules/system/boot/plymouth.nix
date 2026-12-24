{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.boot.plymouth;

  plymouthLogos = pkgs.runCommand "plymouth-logos" { inherit (cfg) logo; } ''
    mkdir -p $out

    mkdir -p $out/etc/plymouth
    ln -s $logo $out/etc/plymouth/logo.png

    mkdir -p $out/share/plymouth/themes/spinner
    ln -s $logo $out/share/plymouth/themes/spinner/watermark.png

    mkdir -p $out/share/plymouth/themes/spinfinity
    ln -s $logo $out/share/plymouth/themes/spinfinity/header-image.png

    for flavour in mocha macchiato latte frappe; do
      mkdir -p $out/share/plymouth/themes/catppuccin-"$flavour"
      ln -s $logo $out/share/plymouth/themes/catppuccin-"$flavour"/header-image.png
    done
  '';

  themesEnv = pkgs.buildEnv {
    name = "plymouth-themes";
    paths = [
      cfg.package
      plymouthLogos
    ]
    ++ cfg.themePackages;
  };

  configFile = pkgs.writeText "plymouthd.conf" ''
    [Daemon]
    ShowDelay=${toString cfg.showDelay}
    DeviceTimeout=8
    Theme=${cfg.theme}
    ThemeDir=${themesEnv}/share/plymouth/themes
    ${cfg.extraConfig}
  '';

  fontsConf = pkgs.writeText "plymouth-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
        <dir>/etc/plymouth/fonts</dir>
    </fontconfig>
  '';
in
{
  options.boot.plymouth = {
    enable = lib.mkEnableOption "Plymouth boot splash screen";

    package = lib.mkOption {
      type = lib.types.package;
      # Do not override `systemdSupport = false`: nixpkgs ties *udev* support
      # to it ("-Dudev=enabled/disabled"), and without udev plymouth's device
      # manager falls back to the device that exists at startup (simpledrm)
      # and never follows hotplug -- the splash then freezes on screen when
      # the real KMS driver takes the device over. The compile-time systemd
      # *integration* is inert here: its code paths are guarded by
      # `--attach-to-session`, which this system does not use.
      default = (
        pkgs.plymouth.overrideAttrs (o: {
          mesonFlags = o.mesonFlags ++ [
            "-Druntime-plugins=false"
          ];
        })
      );
      defaultText = lib.literalExpression "pkgs.plymouth";
      description = "The plymouth package to use.";
    };

    font = lib.mkOption {
      default = "${pkgs.dejavu_fonts.minimal}/share/fonts/truetype/DejaVuSans.ttf";
      defaultText = lib.literalExpression ''
        "''${pkgs.dejavu_fonts.minimal}/share/fonts/truetype/DejaVuSans.ttf"
      '';
      type = lib.types.path;
      description = "Font file made available for displaying text on the splash screen.";
    };

    themePackages = lib.mkOption {
      default = [ ];
      type = lib.types.listOf lib.types.package;
      description = "Extra theme packages for plymouth.";
    };

    theme = lib.mkOption {
      default = "bgrt";
      type = lib.types.str;
      description = "Splash screen theme.";
    };

    logo = lib.mkOption {
      type = lib.types.path;
      default = "${pkgs.nixos-icons}/share/icons/hicolor/48x48/apps/nix-snowflake-white.png";
      defaultText = lib.literalExpression ''
        "''${pkgs.nixos-icons}/share/icons/hicolor/48x48/apps/nix-snowflake-white.png"
      '';
      description = "Logo displayed on the splash screen.";
    };

    showDelay = lib.mkOption {
      type = lib.types.numbers.nonnegative;
      default = 0;
      example = 0.5;
      description = "Time (in seconds) to delay the splash screen.";
    };

    extraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Literal string appended to the generated plymouthd.conf.";
    };
  };

  config = lib.mkIf cfg.enable {
    boot.kernelParams = [ "splash" ];

    environment.systemPackages = [ cfg.package ];

    environment.etc = {
      "plymouth/plymouthd.conf".source = configFile;
      "plymouth/plymouthd.defaults".source = "${cfg.package}/share/plymouth/plymouthd.defaults";
      "plymouth/logo.png".source = cfg.logo;
      "plymouth/themes".source = "${themesEnv}/share/plymouth/themes";
      "plymouth/plugins".source = "${cfg.package}/lib/plymouth";
    };

    dinit.tmpfiles.rules = [
      "d /run/plymouth 0755 root root 0 -"
      "L+ /run/plymouth/plymouthd.defaults - - - - /etc/plymouth/plymouthd.defaults"
      "L+ /run/plymouth/themes - - - - /etc/plymouth/themes"
      "L+ /run/plymouth/plugins - - - - /etc/plymouth/plugins"
    ];

    boot.initrd = {
      path = [ cfg.package ];

      contents = [
        {
          target = "/etc/initrd-release";
          source = pkgs.writeText "initrd-release" "DINIT_INITRD=1\n";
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
          target = "/etc/plymouth/logo.png";
          source = cfg.logo;
        }
        {
          target = "/etc/plymouth/themes";
          source = "${themesEnv}/share/plymouth/themes";
        }
        {
          target = "/etc/plymouth/plugins";
          source = "${cfg.package}/lib/plymouth";
        }
        {
          target = "/etc/plymouth/fonts/${builtins.baseNameOf cfg.font}";
          source = cfg.font;
        }
        {
          target = "/etc/fonts/fonts.conf";
          source = fontsConf;
        }
      ];
    };
  };
}
