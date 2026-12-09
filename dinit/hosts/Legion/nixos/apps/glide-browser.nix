{ aohgPkgs, ... }:
{
  environment.systemPackages = [
    aohgPkgs.glide-browser
  ];
    aohg.persistence.home.directories = [
      ".config/glide"
      ".mozilla/glide"
    ];
}
