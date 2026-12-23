# Legion：umbriel 覆盖——general。
{ lib, ... }:
{
  programs.umbriel.settings = {
    general = {
      autostart = lib.mkForce [ ];
    };
  };
}
