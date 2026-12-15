# 用户模块：ELYTerminal（本地预编译 tar.gz 包）。
{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.elyterminal
  ];

  aohg.persistence.home.directories = [
    ".config/ELYTerminal"
    ".local/share/ELYTerminal"
    ".local/state/ELYTerminal"
  ];
}
