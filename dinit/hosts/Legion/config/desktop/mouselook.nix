# Legion 主机：mouselook 用户服务与包。
{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.mouselook
  ];
}
