# Mech 的 aohg 用户配置：host 特定 HM 功能用 qualified aspect 注入。
{ den, ... }:
{
  den.aspects."aohg@Mech".includes = [
    den.aspects.helium
    den.aspects.MechJellyfinMpvShim
    den.aspects.MechReimsVgpu
    den.aspects.MechUmbriel
    den.aspects.splayer-next
  ];
}
