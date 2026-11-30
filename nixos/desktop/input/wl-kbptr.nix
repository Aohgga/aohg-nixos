{ pkgs, ... }:
{
  # 走 wlr-virtual-pointer 协议操作指针，不碰 /dev/uinput，与 ydotool 并行无冲突。
  # 上游没有标签位置和字重的选项，补丁加 [general] label_offset（正值向上）并把标签字体固定为 bold。
  environment.systemPackages = [
    (pkgs.wl-kbptr.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./wl-kbptr/label-tweaks.patch ];
    }))
  ];
}
