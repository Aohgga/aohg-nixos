# 当前平板的 Umbriel 用户配置；Noctalia 使用通用主题配置。
{ lib, ... }:
{
  programs.umbriel.settings = lib.mkForce (lib.importTOML ./umbriel-config.toml);
}
