{ aohgPkgs, ... }:
{
  environment.systemPackages = [
    aohgPkgs.nixd
  ];
}
