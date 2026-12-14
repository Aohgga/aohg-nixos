# Legion 主机：mouselook 用户服务与包。
{ aohgPkgs, ... }:
{
  environment.systemPackages = [
    aohgPkgs.mouselook
  ];
}
