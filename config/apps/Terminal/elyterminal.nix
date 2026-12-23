# 用户模块：ELYTerminal。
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
