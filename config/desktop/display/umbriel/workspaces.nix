# 共享 umbriel 配置（aohg.home 模块）：workspaces
{ ... }:
{
  programs.umbriel.settings = {
    workspaces = {
      back_and_forth = false;
      empty_above = false;
    };
  };
}
