# 启动配置：dinit 实现。
{ ... }:
{
  imports = [
    ./boot/dinit-loader.nix
    ./boot/dinit-plymouth.nix
    ./boot/dinit-confirm.nix
  ];
}
