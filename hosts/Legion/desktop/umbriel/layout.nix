# Legion：umbriel 覆盖——layout。
{ lib, ... }:
{
  programs.umbriel.settings = {
    layout = {
      mode = lib.mkForce "scrolling";
    };
  };
}
