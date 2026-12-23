{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.localsend
  ];
  networking.firewall.allowedTCPPorts = [ 53317 ];
  networking.firewall.allowedUDPPorts = [ 53317 ];
  aohg.persistence.home.directories = [
    ".local/share/org.localsend.localsend_app"
  ];
}
