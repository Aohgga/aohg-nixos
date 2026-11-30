# 用户模块。
{ pkgs, ... }:
{
  packages = [ pkgs.ttyper ];

  xdg.config.files."ttyper/config.toml".source =
    (pkgs.formats.toml { }).generate "ttyper.toml" {
      default_language = "english1000";
      theme.border_type = "rounded";
    };
}
