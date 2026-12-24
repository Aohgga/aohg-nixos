# TB321FU：umbriel 覆盖——layout。
{ config, lib, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    layout = {
      gap = lib.mkForce 8;
      mode = lib.mkForce "scrolling";
    };
  };
}
