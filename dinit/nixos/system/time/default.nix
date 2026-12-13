# 共享：system/time.nix
{ pkgs, ... }:
{
  aohg.services.hwclock.enable = true;

  services.chrony = {
    enable = true;
    configFile = pkgs.writeText "chrony.conf" ''
      pool 2.nixos.pool.ntp.org iburst
      makestep 1.0 3
      rtcsync
      driftfile /var/lib/chrony/drift
      dumpdir /var/lib/chrony
      leapsectz right/UTC
      clientloglimit 100000000
    '';
  };
}
