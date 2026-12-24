# TB321FU：umbriel 覆盖——window_rule。
{ config, lib, ... }:
let
  primaryUser = config.aohg.home.primaryUser;
  sharedWindowRules =
    (import ../../../../config/desktop/display/umbriel/window-rules.nix { inherit config; })
    .aohg.home.users.${primaryUser}.programs.umbriel.settings.window_rule;
in
{
  aohg.home.users.${primaryUser}.programs.umbriel.settings = {
    window_rule = lib.mkForce (sharedWindowRules ++ [
      {
        default_floating = false;
        match.app_id = "^dev\\.noctalia\\.Noctalia$";
      }
    ]);
  };
}
