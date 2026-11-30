# 用户模块：umbriel 自带 hjem 模块（在 nixos/system/core/hjem.nix 的 hjem.extraModules 里
# 引入），这里打开；具体 settings 由各主机写入。
{
  programs.umbriel.enable = true;
}
