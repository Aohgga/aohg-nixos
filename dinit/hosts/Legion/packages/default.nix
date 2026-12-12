# 包定义，按主题拆分（对应 aohg-nixos 的每个应用一个文件）。
# dshSrc/dshPkg 等通过 _module.args 导出。
{ ... }:
{
  imports = [
    ./apps.nix
  ];

  _module.args = {
  };
}
