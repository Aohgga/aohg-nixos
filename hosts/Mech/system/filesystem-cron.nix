# Mech 的文件系统共享在 hosts/Mech/filesystem.nix；这里只保留 dinit 的 btrfs scrub cron。
{ lib, pkgs, ... }:
{
  imports = [ ./filesystem.nix ];

  environment.etc."crontab".text = lib.mkAfter ''
    0 5 1 * * root ${pkgs.btrfs-progs}/bin/btrfs scrub start -B -c 3 / /home
  '';
}
