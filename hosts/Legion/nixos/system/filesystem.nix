{ lib, ... }:
{
  # 根和 /home 是 tmpfs，重启清空；真实分区挂到 /persistent。
  fileSystems = {
    "/" = {
      device = "none";
      fsType = "tmpfs";
      neededForBoot = true;
      options = [
        "mode=0755"
        "size=25%"
      ];
    };

    "/home" = {
      device = "none";
      fsType = "tmpfs";
      neededForBoot = true;
      options = [
        "mode=0755"
        "size=25%"
      ];
    };

    "/persistent" = {
      device = "/dev/disk/by-uuid/b35e382a-92d8-4a14-85f9-8e354d79ecf0";
      fsType = "xfs";
      neededForBoot = true;
      options = [ "x-gvfs-show" ];
    };

    # nix store 还在原分区的 /nix 目录里，bind 到 /nix。
    "/nix" = {
      device = "/persistent/nix";
      fsType = "none";
      neededForBoot = true;
      options = [ "bind" ];
      depends = [ "/persistent" ];
    };

    "/boot" = {
      device = "/dev/disk/by-uuid/4273-BACB";
      fsType = "vfat";
      options = [
        "fmask=0077"
        "dmask=0077"
      ];
    };

    "/data" = {
      device = "/dev/disk/by-uuid/737bd4df-35d2-4d10-942f-d212021435cb";
      fsType = "xfs";
      options = [ "x-gvfs-show" ];
    };
  };

  # swap 由 zram-generator 提供，不用磁盘 swap。
  swapDevices = lib.mkForce [ ];
}
