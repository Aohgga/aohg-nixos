# 共享 umbriel 配置（aohg.home 模块）：include
{ ... }:
{
  programs.umbriel.settings = {
    include = {
      optional = {
        files = [ "noctalia.toml" ];
      };
    };
  };
}
