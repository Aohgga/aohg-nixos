# Legion 的持久化根配置；应用和服务各自在自己的模块文件里登记目录。
{ config, ... }:
{
  aohg.persistence.system.root = "/persistent";
  aohg.persistence.home.root = "/persistent/home/${config.users.users.aohg.name}";
}
