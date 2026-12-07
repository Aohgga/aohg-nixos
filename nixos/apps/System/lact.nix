# lact（GPU 控制工具；仅提供软件包，守护进程按主机通过
# services.lact.enable 启用）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.lact ];
}
