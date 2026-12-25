# TB321FU：umbriel 覆盖——layout。
{ config, lib, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    layout = {
      client_maximize = lib.mkForce "column";
      gap = lib.mkForce 8;
      mode = lib.mkForce "scrolling";
    };
  };
}
