# VirtualBox（仅提供软件包；按主机通过 programs.virtualbox 启用）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.virtualbox ];
    aohg.persistence.home.directories = [
      ".config/VirtualBox"
    ];
}
