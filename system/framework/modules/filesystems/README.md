# 文件系统模块

- `fileSystems` 的挂载和设备处理主要位于 `system/framework/modules/dinit/initrd.nix` 及 `system/framework/modules/dinit/services-*.nix`。
- 当前支持 tmpfs、ext4、xfs、btrfs、9p 和 bind；LUKS/LVM/ZFS 仍需额外 stage-1 脚本。
- Mech 和 TB321FU 的 btrfs wipe 在 initrd 挂载 root 前执行；主机文件系统声明在 `hosts/<Host>/system/filesystem.nix`。
