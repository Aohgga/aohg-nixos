{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.localsend
  ];
    aohg.persistence.home.directories = [
      ".local/share/org.localsend.localsend_app"
    ];
}
