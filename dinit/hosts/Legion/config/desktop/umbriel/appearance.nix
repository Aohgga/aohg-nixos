# Legion：umbriel 覆盖——appearance。
{ lib, ... }:
{
  programs.umbriel.settings = {
    appearance = {
      title_bar = {
        font = lib.mkForce "WenQuanYi WenQuanYi Bitmap Song 12";
        height = lib.mkForce 34;
      };
      corner_radius = lib.mkForce 1;
    };
  };
}
