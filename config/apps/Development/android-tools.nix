# 共享应用：Android 工具和 USB udev 规则由 android-tools 模块提供。
{ ... }:
{
  android-tools.enable = true;
  aohg.persistence.home.directories = [ ".android" ];
}
