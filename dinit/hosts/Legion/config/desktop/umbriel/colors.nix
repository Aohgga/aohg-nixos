# Legion：umbriel 覆盖——colors。
{ lib, ... }:
{
  programs.umbriel.settings = {
    colors = {
      border = {
        unfocused = lib.mkForce "#3a3a3a80";
      };
    };
  };
}
