# Mech：两块设备上的 btrfs 子卷，vfat 的 /boot。
#
# root 与 home-root 每次启动都会重置（btrfs-wipe，与 aohg-nixos 相同）：
# 旧子卷被重命名到 old_roots/old_home_roots，并新建一个全新的；
# /persistent 与 /persist-home 保留数据。
{
  config,
  lib,
  pkgs,
  ...
}:
{
  fileSystems = {
    "/" = {
      device = "/dev/disk/by-uuid/cbada62e-5ebd-4b9d-8a3f-a71a6a75ed98";
      fsType = "btrfs";
      options = [ "subvol=root" "compress=zstd:3" ];
    };
    "/nix" = {
      device = "/dev/disk/by-uuid/cbada62e-5ebd-4b9d-8a3f-a71a6a75ed98";
      fsType = "btrfs";
      options = [ "subvol=nix" "compress=zstd:3" "noatime" ];
    };
    "/home" = {
      device = "/dev/disk/by-uuid/a7d1b984-7af8-49f4-aefb-aa5f53a6c59b";
      fsType = "btrfs";
      neededForBoot = true;
      options = [ "subvol=home-root" "compress=zstd:3" ];
    };
    "/boot" = {
      device = "/dev/disk/by-uuid/12CE-A600";
      fsType = "vfat";
      options = [ "fmask=0077" "dmask=0077" ];
    };
    "/persistent" = {
      device = "/dev/disk/by-uuid/cbada62e-5ebd-4b9d-8a3f-a71a6a75ed98";
      fsType = "btrfs";
      neededForBoot = true;
      options = [ "subvol=persistent" "compress=zstd:3" "noatime" ];
    };
    "/persist-home" = {
      device = "/dev/disk/by-uuid/a7d1b984-7af8-49f4-aefb-aa5f53a6c59b";
      fsType = "btrfs";
      neededForBoot = true;
      options = [ "subvol=home-persist" "compress=zstd:3" "noatime" ];
    };
  };

  aohg.persistence.btrfs.wipe = [
    {
      device = config.fileSystems."/".device;
      mountDir = "/btrfs_tmp";
      subvolume = "root";
      oldDir = "old_roots";
    }
    {
      device = config.fileSystems."/home".device;
      mountDir = "/home_btrfs_tmp";
      subvolume = "home-root";
      oldDir = "old_home_roots";
    }
  ];

  # btrfs scrub：旧 systemd 配置用 services.btrfs.autoScrub（每月 1 日）。
  # 框架没有对应服务，用 cron 补（/ 与 /home 是两块不同设备）。
  environment.etc."crontab".text = lib.mkAfter ''
    0 5 1 * * root ${pkgs.btrfs-progs}/bin/btrfs scrub start -B -c 3 / /home
  '';
}
