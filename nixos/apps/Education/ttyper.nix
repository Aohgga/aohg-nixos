# 用户模块。
{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.ttyper
  ];
  aohg.home.users.aohg = {
  xdg.config.files."ttyper/config.toml".source =
    (pkgs.formats.toml { }).generate "ttyper.toml" {
      default_language = "english1000";
      theme.border_type = "rounded";
    };
};
}
