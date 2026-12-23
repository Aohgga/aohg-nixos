# 上游没有标签位置和字重的选项；本地补丁新增 label_offset，并把标签字体固定为 bold。
{ pkgs, ... }:
{
  environment.systemPackages = [
    (pkgs.wl-kbptr.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ../../../resources/patches/wl-kbptr/label-tweaks.patch ];
    }))
  ];
}
