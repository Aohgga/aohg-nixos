# 共享 umbriel 配置（aohg.home 模块）：include
{ config, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    include = {
      optional = {
        files = [ "noctalia.toml" ];
      };
    };
  };
}
