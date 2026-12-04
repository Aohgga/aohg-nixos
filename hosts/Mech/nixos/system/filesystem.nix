{ config, lib, ... }:
{
  # 真实分区：/、/nix、/home 是 btrfs 子卷，开机由 btrfs-wipe.nix 换成新子卷。
  fileSystems = {
    "/" = {
      device = "/dev/disk/by-uuid/cbada62e-5ebd-4b9d-8a3f-a71a6a75ed98";
      fsType = "btrfs";
      options = [
        "subvol=root"
        "compress=zstd:3"
      ];
    };

    "/nix" = {
      device = "/dev/disk/by-uuid/cbada62e-5ebd-4b9d-8a3f-a71a6a75ed98";
      fsType = "btrfs";
      options = [
        "subvol=nix"
        "compress=zstd:3"
        "noatime"
      ];
    };

    "/home" = {
      device = "/dev/disk/by-uuid/a7d1b984-7af8-49f4-aefb-aa5f53a6c59b";
      fsType = "btrfs";
      neededForBoot = true;
      options = [
        "subvol=home-root"
        "compress=zstd:3"
        "x-gvfs-show"
      ];
    };

    "/boot" = {
      device = "/dev/disk/by-uuid/12CE-A600";
      fsType = "vfat";
      options = [
        "fmask=0077"
        "dmask=0077"
      ];
    };

    "/persistent" = {
      device = "/dev/disk/by-uuid/cbada62e-5ebd-4b9d-8a3f-a71a6a75ed98";
      fsType = "btrfs";
      neededForBoot = true;
      options = [
        "subvol=persistent"
        "compress=zstd:3"
        "noatime"
      ];
    };

    "/persist-home" = {
      device = "/dev/disk/by-uuid/a7d1b984-7af8-49f4-aefb-aa5f53a6c59b";
      fsType = "btrfs";
      neededForBoot = true;
      options = [
        "subvol=home-persist"
        "compress=zstd:3"
        "noatime"
      ];
    };
  };

  # 开机前把 root / home-root 子卷换成新子卷，旧的归档 14 天。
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

  services.btrfs.autoScrub = {
    enable = true;
    fileSystems = [
      "/"
      "/home"
    ];
    interval = "monthly";
  };

  # swap 由 zram-generator 提供，不用磁盘 swap。
  swapDevices = lib.mkForce [ ];
}
