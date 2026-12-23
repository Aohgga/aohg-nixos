# 系统持久化；其余环境变量由桌面模块共享。
{ ... }:
{
  config = {
    aohg.persistence.system.directories = [ "/var/lib/dbus" ];
  };
}
