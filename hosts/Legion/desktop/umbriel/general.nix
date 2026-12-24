# Legion：umbriel 覆盖——general。
{ config, lib, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    general = {
      autostart = lib.mkForce [ ];
    };
  };
}
