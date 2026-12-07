# 包定义，按主题拆分（对应 aohg-nixos 的每个应用一个文件）。
# 所有内容都通过 _module.args 导出。
{ pkgs, ... }:
let

  aohgPkgs = pkgs.extend (import ../../pkgs);
in
{
  imports = [
    ./apps.nix
  ];

  _module.args = {
  };
}
