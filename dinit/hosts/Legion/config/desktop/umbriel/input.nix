# Legion：umbriel 覆盖——input。
{ lib, ... }:
{
  programs.umbriel.settings = {
    input = {
      cursor = {
        size = lib.mkForce 24;
        theme = lib.mkForce "miku-cursor-linux";
      };
    };
  };
}
