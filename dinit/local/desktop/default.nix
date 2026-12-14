# 本地桌面模块：umbriel 会话、主题、输入、会话服务。
{ ... }:
{
  imports = [
    ./umbriel-settings.nix
    ./input/input.nix
    ./session
    ./theme/theme.nix
  ];
}
