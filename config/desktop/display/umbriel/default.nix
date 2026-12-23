# 共享 umbriel 配置的 aohg.home 模块组合根。
{
  imports = [
    ./layout.nix
    ./workspaces.nix
    ./overview.nix
    ./input.nix
    ./keybinds.nix
    ./appearance.nix
    ./layer-rules.nix
    ./window-rules.nix
    ./general.nix
    ./security-rules.nix
    ./include.nix
  ];
}
