# 共享：system/time.nix
{ pkgs, ... }:
{
  # 只读取一次 RTC，作为合并后的早期 oneshot（rcboot）的一部分。
  dinit.tasks.hwclock = {
    command = "${pkgs.util-linux}/bin/hwclock --hctosys";
  };
  dinit.taskGroups.rcboot = [ "hwclock" ];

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
