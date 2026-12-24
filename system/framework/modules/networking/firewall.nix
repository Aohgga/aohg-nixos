# 入站防火墙（nftables），提供与 NixOS 类似的端口选项。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.networking.firewall;

  inputRules = lib.concatStringsSep "\n" (
    [
      ''iif "lo" accept''
      "ct state established,related accept"
      "ct state invalid drop"
      "ip protocol icmp accept"
      "ip6 nexthdr ipv6-icmp accept"
      "udp dport 68 accept"
      "udp dport 546 accept"
    ]
    ++ map (p: "tcp dport ${toString p} accept") cfg.allowedTCPPorts
    ++ map (p: "udp dport ${toString p} accept") cfg.allowedUDPPorts
    ++ map (r: "udp dport ${toString r.from}-${toString r.to} accept") cfg.allowedUDPPortRanges
    ++ [ cfg.extraInputRules ]
  );
in
{
  options.networking.firewall = {
    enable = lib.mkEnableOption "nftables input filter";

    allowedTCPPorts = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      default = [ ];
      description = "TCP ports to accept on the input chain.";
    };

    allowedUDPPorts = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      default = [ ];
      description = "UDP ports to accept on the input chain.";
    };

    allowedUDPPortRanges = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            from = lib.mkOption { type = lib.types.port; };
            to = lib.mkOption { type = lib.types.port; };
          };
        }
      );
      default = [ ];
      description = "UDP port ranges to accept on the input chain.";
    };

    extraInputRules = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Raw nftables rules appended to the input chain.";
    };

    extraForwardRules = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Raw nftables rules appended to the forward chain.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ pkgs.nftables ];

    dinit.services.nftables = {
      type = "scripted";
      command = pkgs.writeShellScript "nftables-rules" ''
        set -e
        ${pkgs.nftables}/bin/nft -f - <<EOF
        table inet filter {
          chain input {
            type filter hook input priority filter; policy drop;
        ${inputRules}
          }
          chain forward {
            type filter hook forward priority filter; policy drop;
        ${cfg.extraForwardRules}
          }
          chain output {
            type filter hook output priority filter; policy accept;
          }
        }
        EOF
      '';
      depends-on = [ "rcboot" ];
      restart = false;
      "log-type" = "buffer";
    };
  };
}
