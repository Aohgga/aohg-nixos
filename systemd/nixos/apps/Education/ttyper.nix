{ config, pkgs, ... }:
let
  user = config.aohg.primaryUser.name;
in
{
  aohg.packages = [ pkgs.ttyper ];

  hjem.users.${user}.xdg.config.files."ttyper/config.toml".source =
    (pkgs.formats.toml { }).generate "ttyper.toml" {
      default_language = "english1000";
      theme.border_type = "rounded";
    };
}
