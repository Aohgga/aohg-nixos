# Legion：swayimg 的点阵字体补丁（原配置只在 Legion 打）。
{ pkgs, ... }:
{
  environment.systemPackages = [
    (pkgs.swayimg.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./swayimg/mono-bitmap.patch ];
    }))
  ];
}
