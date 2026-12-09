{ aohgPkgs, ... }:
{
  environment.systemPackages = [
    aohgPkgs.helium
  ];
    aohg.persistence.home.directories = [
      ".config/net.imput.helium"
    ];
}
