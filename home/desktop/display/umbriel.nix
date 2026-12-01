# 用户模块：umbriel 自带 hjem 模块（在 nixos/system/core/hjem.nix 的 hjem.extraModules 里
# 引入），这里打开并引入共享配置模块；主机差异在 hosts/<Host>/home/desktop/umbriel.nix。
{
  imports = [ ./umbriel ];
  programs.umbriel.enable = true;
}
