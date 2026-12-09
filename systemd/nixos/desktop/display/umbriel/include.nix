# 共享 umbriel 配置（hjem 模块）：include
{ config, ... }:
let
  user = config.aohg.primaryUser.name;
in
{
  hjem.users.${user}.programs.umbriel.settings = {
    include = {
      optional = {
        files = [ "noctalia.toml" ];
      };
    };
  };
}
