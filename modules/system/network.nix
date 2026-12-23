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
    services.networkmanager.enable = true;
    programs.resolvconf.settings = lib.mkForce {
      interface_order = [
        "lo"
        "lo[0-9]"
      ];
      resolv_conf = "/run/resolvconf/resolv.conf";
      libc_restart = false;
    };
    environment.etc."resolv.conf".source = "/run/resolvconf/resolv.conf";
    services.mihomo = {
      package = pkgs.mihomo;
      dataDir = "/var/lib/private/mihomo";
    };
    dinit.services.mihomo.depends-on = lib.mkForce (
      [ "tmpfiles" ] ++ lib.optionals (config.dinit.services ? agenix) [ "agenix" ]
    );
    networking.firewall.allowedTCPPorts = lib.optional (config.dinit.services ? jellyfin) 8096;
  };
}
