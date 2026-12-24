# TB321FU：umbriel 覆盖——keybinds。
{ config, lib, ... }:
let
  primaryUser = config.aohg.home.primaryUser;
  # 从共享 keybinds 继承，再移除 TB 不需要的键并覆盖 TB 的差异。
  sharedKeybinds =
    (import ../../../../config/desktop/display/umbriel/keybinds.nix { inherit config; })
    .aohg.home.users.${primaryUser}.programs.umbriel.settings.keybinds;
in
{
  aohg.home.users.${primaryUser}.programs.umbriel.settings = {
    keybinds = lib.mkForce (
      builtins.removeAttrs sharedKeybinds [ "Mod+A" "Mod+Q" ]
      // {
        "Mod+Alt+F" = "window-toggle-maximize";
        "Mod+Backspace" = "window-close";
        "Mod+D" = {
          action = "spawn kitty --app-id float_term";
          repeat = false;
        };
        "Mod+Shift+Escape" = {
          action = "spawn noctalia msg plugin tb321fu/keypad:control all toggle";
          repeat = false;
        };
        "Mod+Shift+Return" = {
          action = "spawn noctalia msg panel-toggle launcher";
          repeat = false;
        };
        "Mod+Shift+WheelDown" = {
          action = "window-move-to-workspace-next";
          cooldown_ms = 150;
        };
        "Mod+Shift+WheelUp" = {
          action = "window-move-to-workspace-previous";
          cooldown_ms = 150;
        };
        XF86PowerOff = {
          action = "spawn noctalia msg panel-toggle session";
          allow_when_locked = true;
          repeat = false;
        };
      }
    );
  };
}
