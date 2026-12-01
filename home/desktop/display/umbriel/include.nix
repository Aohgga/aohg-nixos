# 共享 umbriel 配置（hjem 模块）：include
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
