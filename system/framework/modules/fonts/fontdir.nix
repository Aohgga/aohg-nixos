# 官方 NixOS fonts.fontDir 模块的 dinit 版本（无 X server 相关部分）。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.fonts.fontDir;

  x11Fonts = pkgs.callPackage (
    {
      runCommand,
      gzip,
      font-alias,
      mkfontscale,
    }:
    runCommand "X11-fonts"
      {
        preferLocalBuild = true;
        nativeBuildInputs = [
          gzip
          mkfontscale
        ];
      }
      ''
        mkdir -p "$out/share/X11/fonts"
        font_regexp='.*\.\(ttf\|ttc\|otb\|otf\|pcf\|pfa\|pfb\|bdf\)\(\.gz\)?'
        find ${toString config.fonts.packages} -regex "$font_regexp" \
          -exec ln -sf -t "$out/share/X11/fonts" '{}' \;
        cd "$out/share/X11/fonts"
        ${lib.optionalString cfg.decompressFonts ''
          gunzip -f *.gz
        ''}
        mkfontscale
        mkfontdir
        cat $(find ${pkgs.font-alias}/ -name fonts.alias) >fonts.alias
      ''
  ) { };
in
{
  options.fonts.fontDir = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to create a directory with links to all configured fonts.
      '';
    };

    decompressFonts = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to decompress fonts in the generated font directory.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ x11Fonts ];
    environment.pathsToLink = [ "/share/X11/fonts" ];
  };
}
