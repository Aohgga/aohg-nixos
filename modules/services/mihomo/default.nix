# 官方 services.mihomo 模块的 dinit 版。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.mihomo;
in
{
  options.services.mihomo = {
    enable = lib.mkEnableOption "Mihomo, A rule-based proxy in Go";

    package = lib.mkPackageOption pkgs "mihomo" { };

    configFile = lib.mkOption {
      type = lib.types.path;
      description = "Configuration file to use.";
    };

    webui = lib.mkOption {
      default = null;
      type = lib.types.nullOr lib.types.path;
      example = lib.literalExpression "pkgs.metacubexd";
      description = ''
        Local web interface to use.

        You can also use the following website:
        - metacubexd:
          - <https://d.metacubex.one>
          - <https://metacubex.github.io/metacubexd>
          - <https://metacubexd.pages.dev>
        - yacd:
          - <https://yacd.haishan.me>
        - clash-dashboard:
          - <https://clash.razord.top>
      '';
    };

    extraOpts = lib.mkOption {
      default = null;
      type = lib.types.nullOr lib.types.str;
      description = "Extra command line options to use.";
    };

    tunMode = lib.mkEnableOption ''
      necessary capabilities for Mihomo's service for TUN mode to function properly.

      Keep in mind, that you still need to enable TUN mode manually in Mihomo's configuration
    '';

    processesInfo = lib.mkEnableOption ''
      necessary capabilities for rules about process information such as `process-name`
    '';
  };

  config = lib.mkIf cfg.enable {
    # mihomo TUN 需要 /dev/net/tun；内核模块必须随服务加载。
    boot.kernelModules = [ "tun" ];

    dinit.tmpfiles.rules = [
      "d /var/lib/private/mihomo 0700 root root -"
      "d /dev/net 0755 root root -"
      "c /dev/net/tun 0666 root root - 10:200"
    ];

    dinit.services.mihomo = {
      type = "process";
      command = lib.concatStringsSep " " [
        (lib.getExe cfg.package)
        "-d /var/lib/private/mihomo"
        "-f ${lib.escapeShellArg (toString cfg.configFile)}"
        (lib.optionalString (cfg.webui != null) "-ext-ui ${lib.escapeShellArg (toString cfg.webui)}")
        (lib.optionalString (cfg.extraOpts != null) cfg.extraOpts)
      ];
      depends-on = [ "tmpfiles" ];
      waits-for = [ "NetworkManager" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
