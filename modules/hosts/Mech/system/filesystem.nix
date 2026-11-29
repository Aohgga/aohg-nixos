{ den, ... }:
{
  den.aspects.MechFilesystem = {
    nixos = {
      fileSystems = {
        "/".options = [ "compress=zstd:3" ];
        "/home".options = [
          "compress=zstd:3"
          "x-gvfs-show"
        ];
        "/nix".options = [
          "compress=zstd:3"
          "noatime"
        ];
      };
      services.btrfs.autoScrub = {
        enable = true;
        fileSystems = [
          "/"
          "/home"
        ];
        interval = "monthly";
      };
    };
  };
}
