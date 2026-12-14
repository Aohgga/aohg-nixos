# Mech 的包：只包含主机特定的部分；会话/greeter 包与
# 共享应用来自共享的 config/ 层。
{ ... }:
{
  imports = [ ./apps.nix ];
}
