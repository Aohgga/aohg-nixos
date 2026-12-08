# 共享 umbriel 配置（hjem 模块）：include
{ ... }:
{
  aohg.home.users.aohg.programs.umbriel.settings = {
    include = {
      optional = {
        files = [ "noctalia.toml" ];
      };
    };
  };
}
