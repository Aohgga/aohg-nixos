# TB321FU：umbriel 覆盖——layer_rule。
{ config, lib, ... }:
let
  primaryUser = config.aohg.home.primaryUser;
  # 共享规则列表必须整体覆盖，追加 TB 的 keypad 层规则。
  sharedLayerRules =
    (import ../../../../config/desktop/display/umbriel/layer-rules.nix { inherit config; })
    .aohg.home.users.${primaryUser}.programs.umbriel.settings.layer_rule;
in
{
  aohg.home.users.${primaryUser}.programs.umbriel.settings = {
    layer_rule = lib.mkForce (sharedLayerRules ++ [
      {
        blur = true;
        blur_ignore_alpha = 0.5;
        blur_optimized = false;
        blur_popups = true;
        match = {
          namespace = "^noctalia-plugin:tb321fu/keypad:keyboard_layer$";
        };
      }
    ]);
  };
}
