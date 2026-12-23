# 对外的 umbriel 配置接口：只暴露 programs.umbriel.settings。
# per-user 的 home 数据模型是实现细节，由本模块映射到主用户。
{ config, lib, ... }:
let
  cfg = config.programs.umbriel;
in
{
  options.programs.umbriel.settings = lib.mkOption {
    type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
    default = null;
    description = "Umbriel settings written to the primary user's ~/.config/umbriel/config.toml.";
  };

  config = lib.mkIf (cfg.settings != null) {
    aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = cfg.settings;
  };
}
