# Mech：reims-vgpu 支持。
{ ... }:
{
  reims-vgpu.enable = true;
  aohg.persistence.home.directories = [
    ".config/reims-ctl"
    ".local/share/reims-ctl"
  ];
}
