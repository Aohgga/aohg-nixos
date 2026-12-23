# 通用 btrfs wipe 声明：共享配置只写 aohg.persistence.btrfs.wipe；由 dinit 初始化阶段实现。
{
  config,
  ...
}:
let
  cfg = config.aohg.persistence.btrfs;
in
{
  imports = [ ./options.nix ];

  config =
    {
      dinit.initrd.wipeSubvolumes = map (w: {
        inherit (w)
          device
          subvolume
          oldDir
          mountDir
          ;
      }) cfg.wipe;
    };
}
