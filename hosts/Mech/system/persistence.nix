# Mech 的持久化根配置；应用和服务各自在自己的模块文件里登记目录。
{ config, ... }:
{
  aohg.persistence.home.root = "/persist-home/home/${config.users.users.aohg.name}";
}
