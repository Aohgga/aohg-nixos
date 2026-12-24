# Mech：lact 守护进程。
{ ... }:
{
  services.lact.enable = true;
  aohg.persistence.home.directories = [ ".config/lact" ];
  aohg.persistence.system.directories = [ "/etc/lact" ];
}
