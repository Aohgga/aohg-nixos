# btrfs 子卷擦除（impermanence 风格）：各主机声明哪些子卷在启动时重置；
# 框架的脚本化 initrd 会先把旧子卷改名移走，并在挂载 root 之前
# 创建一个全新的空子卷。
{
  config,
  lib,
  ...
}:
{
  options.aohg.persistence.btrfs.wipe = lib.mkOption {
    type = lib.types.listOf (
      lib.types.submodule {
        options = {
          device = lib.mkOption { type = lib.types.str; };
          mountDir = lib.mkOption { type = lib.types.str; };
          subvolume = lib.mkOption { type = lib.types.str; };
          oldDir = lib.mkOption { type = lib.types.str; };
        };
      }
    );
    default = [ ];
    description = "挂载 root 之前要重置的 btrfs 子卷（按主机声明）。";
  };

  config.dinit.initrd.wipeSubvolumes = map (w: {
    inherit (w) device subvolume oldDir mountDir;
  }) config.aohg.persistence.btrfs.wipe;
}
