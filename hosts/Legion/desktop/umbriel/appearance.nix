# Legion：umbriel 覆盖——appearance。
{ config, lib, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    appearance = {
      title_bar = {
        font = lib.mkForce "WenQuanYi WenQuanYi Bitmap Song 12";
        height = lib.mkForce 34;
      };
      corner_radius = lib.mkForce 1;
    };
  };
}
