# Legion 主机：services/network.nix
{
  config,
  lib,
  pkgs,
  mihomoPkg,
  ...
}:
{
  environment.variables.YDOTOOL_SOCKET = "/run/ydotoold/socket";

  dinit.services.ydotoold = {
    type = "process";
    command = "${pkgs.ydotool}/bin/ydotoold --socket-path=/run/ydotoold/socket --socket-perm=0600";
    run-as = "aohg";
    "working-dir" = "/home/aohg";
    depends-on = [ "tmpfiles" ];
    waits-for = [
      "udev-settle"
      "local-fs"
    ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  programs.resolvconf.enable = true;

  programs.resolvconf.settings = lib.mkForce {
    interface_order = [
      "lo"
      "lo[0-9]"
    ];
    resolv_conf = "/run/resolvconf/resolv.conf";
    libc_restart = false;
  };

  environment.etc."resolv.conf".source = "/run/resolvconf/resolv.conf";

  services.networkmanager.enable = true;

  dinit.services.mihomo = {
    type = "process";
    command = "${mihomoPkg}/bin/mihomo -d /var/lib/private/mihomo -f /run/agenix/mihomo-config";
    depends-on = [ "agenix" ];
    waits-for = [ "NetworkManager" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  dinit.services.nftables = {
    type = "scripted";
    command = "${pkgs.writeShellScript "nftables-rules" ''
      set -e
      ${pkgs.nftables}/bin/nft -f - <<EOF
      table inet filter {
        chain input {
          type filter hook input priority filter; policy drop;
          iif "lo" accept
          ct state established,related accept
          ct state invalid drop
          ip protocol icmp accept
          ip6 nexthdr ipv6-icmp accept
          udp dport 68 accept
          udp dport 546 accept
          tcp dport 22 accept
          ${lib.optionalString (config.dinit.services ? jellyfin) "tcp dport 8096 accept\n    "}tcp dport 53317 accept
          udp dport 53317 accept
        }
        chain forward {
          type filter hook forward priority filter; policy drop;
        }
        chain output {
          type filter hook output priority filter; policy accept;
        }
      }
      EOF
    ''}";
    depends-on = [ "rcboot" ];
    restart = false;
    "log-type" = "buffer";
  };
}
