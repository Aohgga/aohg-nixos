# mihomo（代理客户端）。代理服务直接使用 pkgs.mihomo；
# 这个应用条目负责把 `mihomo` CLI 放到 PATH 上。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.mihomo ];
}
