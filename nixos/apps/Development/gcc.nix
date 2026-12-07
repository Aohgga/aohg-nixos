{ aohgPkgs, ... }:
{
  environment.systemPackages = [
    aohgPkgs.gcc
  ];
}
