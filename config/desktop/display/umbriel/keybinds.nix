# 共享 umbriel 配置（aohg.home 模块）：keybinds
{ config, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    keybinds = {
      "Mod+1" = "workspace-switch --index 1";
      "Mod+2" = "workspace-switch --index 2";
      "Mod+3" = "workspace-switch --index 3";
      "Mod+4" = "workspace-switch --index 4";
      "Mod+5" = "workspace-switch --index 5";
      "Mod+6" = "workspace-switch --index 6";
      "Mod+7" = "workspace-switch --index 7";
      "Mod+8" = "workspace-switch --index 8";
      "Mod+9" = "workspace-switch --index 9";
      "Mod+A" = "window-toggle-maximize";
      "Mod+Alt+Equal" = "window-modify-secondary-extent 0.1";
      "Mod+Alt+Minus" = "window-modify-secondary-extent -0.1";
      "Mod+Alt+R" = "window-cycle-secondary-extent";
      "Mod+Alt+Shift+R" = "window-cycle-secondary-extent-back";
      "Mod+Bracketleft" = "window-focus-previous";
      "Mod+Bracketright" = "window-focus-next";
      "Mod+C" = "column-center";
      "Mod+Comma" = "output-focus-left";
      "Mod+Ctrl+1" = "window-move-to-workspace-silent --index 1";
      "Mod+Ctrl+2" = "window-move-to-workspace-silent --index 2";
      "Mod+Ctrl+3" = "window-move-to-workspace-silent --index 3";
      "Mod+Ctrl+4" = "window-move-to-workspace-silent --index 4";
      "Mod+Ctrl+5" = "window-move-to-workspace-silent --index 5";
      "Mod+Ctrl+6" = "window-move-to-workspace-silent --index 6";
      "Mod+Ctrl+7" = "window-move-to-workspace-silent --index 7";
      "Mod+Ctrl+8" = "window-move-to-workspace-silent --index 8";
      "Mod+Ctrl+9" = "window-move-to-workspace-silent --index 9";
      "Mod+Ctrl+F" = "window-toggle-maximize";
      "Mod+Ctrl+H" = "window-consume-or-expel-left";
      "Mod+Ctrl+J" = "column-focus-tab-next";
      "Mod+Ctrl+K" = "column-focus-tab-previous";
      "Mod+Ctrl+L" = "window-consume-or-expel-right";
      "Mod+Ctrl+O" = "window-move-to-workspace-silent-next";
      "Mod+Ctrl+S" = "window-restore-from-scratchpad";
      "Mod+Ctrl+T" = "workspace-set-layout toggle";
      "Mod+Ctrl+U" = "window-move-to-workspace-silent-previous";
      "Mod+Down" = "window-focus-down";
      "Mod+End" = "column-focus-last";
      "Mod+Equal" = "window-modify-primary-extent 0.1";
      "Mod+F" = "window-toggle-maximize-to-edges";
      "Mod+H" = "window-focus-left";
      "Mod+Home" = "column-focus-first";
      "Mod+J" = "window-focus-down";
      "Mod+K" = "window-focus-up";
      "Mod+L" = "window-focus-right";
      "Mod+Left" = "window-focus-left";
      "Mod+Minus" = "window-modify-primary-extent -0.1";
      "Mod+MouseMiddle" = "layout-scroll-drag";
      "Mod+O" = "workspace-next";
      "Mod+Page_Down" = "workspace-next";
      "Mod+Page_Up" = "workspace-previous";
      "Mod+Period" = "output-focus-right";
      "Mod+Q" = "window-close";
      "Mod+R" = "window-cycle-primary-extent";
      "Mod+Right" = "window-focus-right";
      "Mod+S" = "scratchpad-toggle";
      "Mod+Shift+1" = "window-move-to-workspace --index 1";
      "Mod+Shift+2" = "window-move-to-workspace --index 2";
      "Mod+Shift+3" = "window-move-to-workspace --index 3";
      "Mod+Shift+4" = "window-move-to-workspace --index 4";
      "Mod+Shift+5" = "window-move-to-workspace --index 5";
      "Mod+Shift+6" = "window-move-to-workspace --index 6";
      "Mod+Shift+7" = "window-move-to-workspace --index 7";
      "Mod+Shift+8" = "window-move-to-workspace --index 8";
      "Mod+Shift+9" = "window-move-to-workspace --index 9";
      "Mod+Shift+Bracketleft" = "window-swap-previous";
      "Mod+Shift+Bracketright" = "window-swap-next";
      "Mod+Shift+C" = "window-center";
      "Mod+Shift+Comma" = "column-move-to-output-left";
      "Mod+Shift+Down" = "window-move-down";
      "Mod+Shift+End" = "column-move-to-last";
      "Mod+Shift+F" = "window-toggle-fullscreen";
      "Mod+Shift+H" = "column-move-left";
      "Mod+Shift+Home" = "column-move-to-first";
      "Mod+Shift+J" = "window-move-down";
      "Mod+Shift+K" = "window-move-up";
      "Mod+Shift+L" = "column-move-right";
      "Mod+Shift+Left" = "column-move-left";
      "Mod+Shift+O" = "window-move-to-workspace-next";
      "Mod+Shift+P" = "window-toggle-pinned";
      "Mod+Shift+Page_Down" = "window-move-to-workspace-next";
      "Mod+Shift+Page_Up" = "window-move-to-workspace-previous";
      "Mod+Shift+Period" = "column-move-to-output-right";
      "Mod+Shift+R" = "window-cycle-primary-extent-back";
      "Mod+Shift+Right" = "column-move-right";
      "Mod+Shift+S" = "window-move-to-scratchpad";
      "Mod+Shift+Space" = "window-focus-switch-floating";
      "Mod+Shift+U" = "window-move-to-workspace-previous";
      "Mod+Shift+Up" = "window-move-up";
      "Mod+Slash" = "cheatsheet-toggle";
      "Mod+Space" = "window-toggle-floating";
      "Mod+Tab" = "scratchpad-focus-next";
      "Mod+U" = "workspace-previous";
      "Mod+Up" = "window-focus-up";
      "Alt+Tab" = {
        action = "spawn noctalia msg window-switcher";
        repeat = false;
      };
      "Mod+Alt+G" = {
        action = "spawn noctalia msg panel-toggle alexander/game-launcher:browser";
        repeat = false;
      };
      "Mod+B" = {
        action = "spawn pgrep bluetui && pkill bluetui || kitty -e --app-id float_term bluetui";
        repeat = false;
      };
      "Mod+D" = {
        action = "spawn noctalia msg panel-toggle launcher";
        repeat = false;
      };
      "Mod+E" = {
        action = "spawn kitty -e yazi";
        repeat = false;
      };
      "Mod+Escape" = {
        action = "spawn noctalia msg panel-toggle session";
        repeat = false;
      };
      "Mod+Grave" = {
        action = "overview-toggle";
        repeat = false;
      };
      "Mod+Shift+Grave" = {
        action = "overview-toggle spread";
        repeat = false;
      };
      "Mod+M" = {
        action = "spawn pgrep musicfox && pkill musicfox || kitty -e --app-id float_term musicfox";
        repeat = false;
      };
      "Mod+N" = {
        action = "spawn noctalia msg panel-toggle noctalia/notes:panel";
        repeat = false;
      };
      "Mod+P" = {
        action = "spawn pgrep wiremix && pkill wiremix || kitty --app-id float_term -e wiremix";
        repeat = false;
      };
      "Mod+Return" = {
        action = "spawn kitty";
        repeat = false;
      };
      "Mod+Semicolon" = {
        action = "spawn noctalia msg panel-toggle launcher /emo";
        repeat = false;
      };
      "Mod+Shift+E" = {
        action = "spawn luciole";
        repeat = false;
      };
      "Mod+Shift+N" = {
        action = "spawn noctalia msg settings-toggle";
        repeat = false;
      };
      "Mod+Shift+Return" = {
        action = "spawn kitty --app-id float_term";
        repeat = false;
      };
      "Mod+Shift+W" = {
        action = "spawn noctalia msg panel-toggle noctalia/wallhaven:browser";
        repeat = false;
      };
      "Mod+V" = {
        action = "spawn noctalia msg panel-toggle clipboard";
        repeat = false;
      };
      "Mod+W" = {
        action = "spawn noctalia msg panel-toggle wallpaper";
        repeat = false;
      };
      "Mod+WheelDown" = {
        action = "workspace-next";
        cooldown_ms = 150;
      };
      "Mod+WheelUp" = {
        action = "workspace-previous";
        cooldown_ms = 150;
      };
      "Mod+X" = {
        action = "spawn noctalia msg bar-toggle";
        repeat = false;
      };
      Print = {
        action = "spawn noctalia msg screenshot-region";
        repeat = false;
      };
      "Shift+Print" = {
        action = "spawn noctalia msg screenshot-fullscreen";
        repeat = false;
      };
      "Shift+XF86AudioLowerVolume" = {
        action = "spawn wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%-";
        allow_when_locked = true;
      };
      "Shift+XF86AudioRaiseVolume" = {
        action = "spawn wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%+";
        allow_when_locked = true;
      };
      XF86AudioLowerVolume = {
        action = "spawn wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-";
        allow_when_locked = true;
      };
      XF86AudioMute = {
        action = "spawn wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
        allow_when_locked = true;
      };
      XF86AudioNext = {
        action = "spawn playerctl next";
        allow_when_locked = true;
      };
      XF86AudioPlay = {
        action = "spawn playerctl play-pause";
        allow_when_locked = true;
      };
      XF86AudioPrev = {
        action = "spawn playerctl previous";
        allow_when_locked = true;
      };
      XF86AudioRaiseVolume = {
        action = "spawn wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+";
        allow_when_locked = true;
      };
      XF86MonBrightnessDown = {
        action = "spawn noctalia msg brightness-down 10";
        allow_when_locked = true;
      };
      XF86MonBrightnessUp = {
        action = "spawn noctalia msg brightness-up 10";
        allow_when_locked = true;
      };
    };
  };
}
