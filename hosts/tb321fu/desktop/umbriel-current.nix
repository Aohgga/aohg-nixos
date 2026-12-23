# 当前平板的 Umbriel/Noctalia 用户配置。
{ lib, ... }:
{
  programs.umbriel.settings = lib.mkForce (lib.importTOML ./umbriel-config.toml);

  aohg.home.xdg.config.files."noctalia/config.toml" = lib.mkForce {
    source = ./noctalia-config.toml;
  };
}
