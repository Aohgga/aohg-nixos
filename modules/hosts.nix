# host 与 user 的实体定义。
# 全局 user 配置走 den.aspects.aohg；host 特定用户配置走 qualified aspect
# den.aspects."aohg@Mech" / den.aspects."aohg@Legion"（见 Den Home Environments 指南）。
{ den, ... }:
{
  den.hosts.x86_64-linux.Mech.users.aohg = { };
  den.hosts.x86_64-linux.Legion.users.aohg = { };

  den.aspects.aohg.includes = [
    den.aspects.common
    # 登录 shell：同时设置 users.users.<name>.shell 与 programs.fish.enable
    (den.batteries.user-shell "fish")
  ];
}
