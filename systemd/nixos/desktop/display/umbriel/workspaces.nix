# 共享 umbriel 配置（hjem 模块）：workspaces
{ config, ... }:
let
  user = config.aohg.primaryUser.name;
in
{
  hjem.users.${user}.programs.umbriel.settings = {
    workspaces = {
      back_and_forth = false;
      empty_above = false;
    };
  };
}
