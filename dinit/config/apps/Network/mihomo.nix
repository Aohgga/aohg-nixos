# mihomo（代理客户端）。代理服务通过 `mihomoPkg` 使用该可执行文件，
# 而它只提供一个模块参数；这个应用条目负责把 `mihomo` CLI
# 放到 PATH 上。
{ mihomoPkg, ... }:
{
  environment.systemPackages = [ mihomoPkg ];
}
