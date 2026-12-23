# Nixpkgs 26.11's input-method module builds the GTK3 imodule cache with
# gtk-query-immodules-3.0 from gtk3.dev while disallowing references to that
# same dev output.  The generated cache only mentions gtk3.dev in its
# "Created by ..." comment, so regenerate it locally without that comment.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  gtk3Cache =
    pkgs.runCommand "gtk3-immodule.cache-fcitx5"
      {
        preferLocalBuild = true;
        allowSubstitutes = false;
        buildInputs = [
          config.i18n.inputMethod.package
          pkgs.gtk3
        ];
      }
      ''
        mkdir -p $out/etc/gtk-3.0/
        GTK_PATH=${config.i18n.inputMethod.package}/lib/gtk-3.0/ \
          ${pkgs.stdenv.hostPlatform.emulator pkgs.buildPackages} \
          gtk-query-immodules-3.0 > $out/etc/gtk-3.0/immodules.cache
        sed -i 's|Created by .*bin/gtk-query-|Created by bin/gtk-query-|' \
          $out/etc/gtk-3.0/immodules.cache
      '';
in
{
  config = lib.mkIf config.i18n.inputMethod.enable {
    i18n.inputMethod.enableGtk3 = lib.mkForce false;
    environment.etc."gtk-3.0/immodules.cache".source = "${gtk3Cache}/etc/gtk-3.0/immodules.cache";
  };
}
