# 网络服务：dinit 使用 openresolv。
{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [ ../../config/system/network/policy.nix ];

  config = {
    networking.networkmanager.enable = true;
    programs.resolvconf.settings = lib.mkForce {
      interface_order = [
        "lo"
        "lo[0-9]"
      ];
      resolv_conf = "/run/resolvconf/resolv.conf";
      libc_restart = false;
    };
    environment.etc."resolv.conf".source = "/run/resolvconf/resolv.conf";
    dinit.tmpfiles.rules = [ "d /run/resolvconf 0755 root root -" ];
  };
}
