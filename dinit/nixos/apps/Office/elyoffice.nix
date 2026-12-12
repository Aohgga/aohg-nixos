# 用户模块：ElyOffice（本地包，源码来自官方 Arch .pkg.tar.zst + buildFHSEnv）。
{ aohgPkgs, ... }:
{
  environment.systemPackages = [
    aohgPkgs.elyoffice
  ];

  aohg.persistence.home.directories = [
    ".config/ElyOffice"
    ".local/share/ElyOffice"
    ".local/state/ElyOffice"
  ];
}
