# Legion：umbriel 覆盖——colors。
{ config, lib, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    colors = {
      border = {
        unfocused = lib.mkForce "#3a3a3a80";
      };
    };
  };
}
