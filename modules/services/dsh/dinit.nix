# dinit 树的 dsh 包：TUI 与 dsh-web 服务共用同一包。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.dsh ];
}
