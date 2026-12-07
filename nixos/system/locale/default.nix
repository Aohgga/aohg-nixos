# Legion 主机：system/locale.nix
{
  lib,
  esc,
  ...
}:
{

  time.timeZone = "Asia/Shanghai";

  i18n.defaultLocale = "zh_CN.UTF-8";

  i18n.supportedLocales = [
    "zh_CN.UTF-8/UTF-8"
    "en_US.UTF-8/UTF-8"
  ];

  environment.etc.issue.text = lib.mkForce ''
    ${esc}[1;32m<<< nixos for aohg >>>${esc}[0m
  '';
}
