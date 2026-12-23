{
  config,
  lib,
  pkgs,
  ...
}:
let
  pluginSource = ./tb321fu-keypad-plugin;
  plugin = pkgs.runCommand "noctalia-plugin-tb321fu-keypad" { } ''
    mkdir -p $out
    cp ${pluginSource}/plugin.toml $out/plugin.toml
    cp ${pluginSource}/keyboard.luau $out/keyboard.luau
    cp ${pluginSource}/layer.luau $out/layer.luau
    cp ${pluginSource}/keypad.luau $out/keypad.luau
    cp ${pluginSource}/control.luau $out/control.luau
    cp -r ${pluginSource}/translations $out/translations
    cp -r ${pluginSource}/icons $out/icons
  '';

in
{
  imports = [ ../../system/tmpfiles.nix ];

  # Expose the repo-local Noctalia plugin at the path Noctalia scans.
  aohg.tmpfiles.rules = [
    "d /home/aohg/.local 0755 aohg users -"
    "d /home/aohg/.local/share/noctalia 0755 aohg users -"
    "d /home/aohg/.local/share/noctalia/plugins 0755 aohg users -"
    "L+ /home/aohg/.local/share/noctalia/plugins/tb321fu-keypad - - - - ${plugin}"
  ];

}
