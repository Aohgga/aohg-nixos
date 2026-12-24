# Legion：umbriel 覆盖——input。
{ config, lib, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    input = {
      cursor = {
        size = lib.mkForce 24;
        theme = lib.mkForce "miku-cursor-linux";
      };
    };
  };
}
