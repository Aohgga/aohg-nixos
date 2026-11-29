{ den, ... }:
{
  den.aspects.i18n = {
    nixos = {
      i18n.defaultLocale = "zh_CN.UTF-8";
      time.timeZone = "Asia/Shanghai";
    };
  };
}
