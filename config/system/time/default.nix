# 共享：system/time.nix
{ pkgs, ... }:
{
  services.chrony = {
    enable = true;
    servers = [ "2.nixos.pool.ntp.org" ];
    makestep = {
      enable = true;
      threshold = 1.0;
      limit = 3;
    };
    enableRTCTrimming = false;
    extraConfig = ''
      rtcsync
      dumpdir /var/lib/chrony
      leapsectz right/UTC
      clientloglimit 100000000
    '';
  };
}
