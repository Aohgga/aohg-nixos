# HTTP 代理环境变量（与 NixOS 的 networking.proxy 对应）。
#
# 同时下发到登录 shell（environment.variables）和图形会话（pam_env），
# 否则 greeter/合成器里启动的应用看不到代理。
{
  config,
  lib,
  ...
}:
let
  cfg = config.networking.proxy;
in
{
  options.networking.proxy = {
    default = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "http://127.0.0.1:7890";
      description = "Default proxy for http_proxy/https_proxy.";
    };

    allProxy = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "socks5://127.0.0.1:7890";
      description = "Value for all_proxy.";
    };

    noProxy = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1,localhost,::1";
      description = "Value for no_proxy.";
    };
  };

  config = lib.mkIf (cfg.default != null) {
    environment.variables = {
      http_proxy = cfg.default;
      https_proxy = cfg.default;
      no_proxy = cfg.noProxy;
    }
    // lib.optionalAttrs (cfg.allProxy != null) {
      all_proxy = cfg.allProxy;
    };

    security.pam.environment = {
      http_proxy.default = cfg.default;
      https_proxy.default = cfg.default;
      no_proxy.default = cfg.noProxy;
    }
    // lib.optionalAttrs (cfg.allProxy != null) {
      all_proxy.default = cfg.allProxy;
    };
  };
}
