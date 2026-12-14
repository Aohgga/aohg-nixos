# 启动清单（dsh profile 专属），由 hosts/*/profiles/dsh.nix 引入。
{ ... }:
{
  services.dsh-web.enable = true;
}
