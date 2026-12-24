# Legion：umbriel 覆盖——layout。
{ config, lib, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    layout = {
      mode = lib.mkForce "scrolling";
    };
  };
}
