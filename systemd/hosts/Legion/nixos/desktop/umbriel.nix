# 用户模块：Legion 的 umbriel 配置（只写和共享模块不同的部分，覆盖项用 lib.mkForce）。
{ config, lib, pkgs, ... }:
let
  user = config.aohg.primaryUser.name;
in
{
  hjem.users.${user}.programs.umbriel.settings = {
    layout = {
      mode = lib.mkForce "scrolling";
    };
    output = {
      eDP-1 = {
        enabled = true;
        focus_at_startup = true;
        mode = "1920x1080@60.164";
        position = [ 0 0 ];
        scale = 1.0;
        transform = "normal";
        workspaces = "dynamic";
        min_workspaces = 1;
        workspace_axis = "vertical";
      };
      DP-1 = {
        enabled = true;
        mode = "3840x2160@59.997";
        position = [ 1920 0 ];
        scale = 1.6;
        transform = "normal";
        tearing = true;
        direct_scanout = true;
        bit_depth = 10;
        workspaces = "dynamic";
        min_workspaces = 1;
        workspace_axis = "vertical";
      };
    };
    input = {
      cursor = {
        size = lib.mkForce 24;
        theme = lib.mkForce "miku-cursor-linux";
      };
    };
    keybinds = {
      "Alt+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Alt+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Alt+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Alt+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Alt+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Alt+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Alt+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Alt+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Alt+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Alt+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Alt+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Alt+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Alt+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Alt+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Ctrl+Alt+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Ctrl+Alt+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Ctrl+Alt+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Ctrl+Alt+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Ctrl+Alt+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Ctrl+Alt+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Ctrl+Alt+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Ctrl+Alt+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Ctrl+Alt+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Ctrl+Alt+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Ctrl+Alt+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Ctrl+Alt+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Ctrl+Alt+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Ctrl+Alt+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Ctrl+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Ctrl+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Ctrl+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Ctrl+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Ctrl+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Ctrl+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Ctrl+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Ctrl+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Ctrl+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Ctrl+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Ctrl+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Ctrl+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Ctrl+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Ctrl+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      KP_0 = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      KP_1 = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      KP_2 = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      KP_3 = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      KP_4 = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      KP_5 = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      KP_6 = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      KP_7 = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      KP_8 = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      KP_9 = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      KP_Add = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      KP_Divide = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      KP_Multiply = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      KP_Subtract = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Mod+G" = {
        action = "spawn wl-kbptr";
        repeat = false;
      };
      "Shift+Alt+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Shift+Alt+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Shift+Alt+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Shift+Alt+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Shift+Alt+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Shift+Alt+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Shift+Alt+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Shift+Alt+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Shift+Alt+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Shift+Alt+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Shift+Alt+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Shift+Alt+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Shift+Alt+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Shift+Alt+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Shift+Ctrl+Alt+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Shift+Ctrl+Alt+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Shift+Ctrl+Alt+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Shift+Ctrl+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Shift+Ctrl+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Shift+Ctrl+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Shift+Ctrl+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Shift+Ctrl+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Shift+Ctrl+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Shift+Ctrl+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Shift+Ctrl+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Shift+Ctrl+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Shift+Ctrl+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Shift+Ctrl+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Shift+Ctrl+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Shift+Ctrl+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Shift+Ctrl+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Shift+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Shift+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Shift+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Shift+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Shift+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Shift+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Shift+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Shift+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Shift+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Shift+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Shift+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Shift+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Shift+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Shift+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Mod+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Mod+Shift+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Mod+Ctrl+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Mod+Alt+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_0" = {
        action = "spawn ydotool click 0x41";
        release = "spawn ydotool click 0x81";
        repeat = false;
      };
      "Mod+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Mod+Shift+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Mod+Ctrl+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Mod+Alt+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_1" = {
        action = "spawn mouselook start sw -1 1 600";
        release = "spawn mouselook stop sw";
        repeat = false;
      };
      "Mod+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Mod+Shift+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Mod+Ctrl+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Mod+Alt+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_2" = {
        action = "spawn mouselook start s 0 1 600";
        release = "spawn mouselook stop s";
        repeat = false;
      };
      "Mod+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Mod+Shift+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Mod+Ctrl+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Mod+Alt+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_3" = {
        action = "spawn mouselook start se 1 1 600";
        release = "spawn mouselook stop se";
        repeat = false;
      };
      "Mod+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Mod+Shift+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Mod+Ctrl+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Mod+Alt+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_4" = {
        action = "spawn mouselook start w -1 0 600";
        release = "spawn mouselook stop w";
        repeat = false;
      };
      "Mod+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Mod+Shift+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Mod+Ctrl+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Mod+Alt+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_5" = {
        action = "spawn ydotool click 0x40";
        release = "spawn ydotool click 0x80";
        repeat = false;
      };
      "Mod+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Mod+Shift+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Mod+Ctrl+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Mod+Alt+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_6" = {
        action = "spawn mouselook start e 1 0 600";
        release = "spawn mouselook stop e";
        repeat = false;
      };
      "Mod+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Mod+Shift+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Mod+Ctrl+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Mod+Alt+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_7" = {
        action = "spawn mouselook start nw -1 -1 600";
        release = "spawn mouselook stop nw";
        repeat = false;
      };
      "Mod+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Mod+Shift+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Mod+Ctrl+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Mod+Alt+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_8" = {
        action = "spawn mouselook start up 0 -1 600";
        release = "spawn mouselook stop up";
        repeat = false;
      };
      "Mod+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Mod+Shift+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Mod+Ctrl+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Mod+Alt+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_9" = {
        action = "spawn mouselook start ne 1 -1 600";
        release = "spawn mouselook stop ne";
        repeat = false;
      };
      "Mod+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Mod+Shift+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Mod+Ctrl+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Mod+Alt+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_Add" = {
        action = "spawn mouselook scale 0.1";
        release = "spawn mouselook scale 1";
        repeat = false;
      };
      "Mod+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Mod+Shift+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Mod+Ctrl+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Mod+Alt+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Mod+Shift+Ctrl+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Mod+Shift+Alt+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Mod+Ctrl+Alt+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Mod+Shift+Ctrl+Alt+KP_Divide" = {
        action = "spawn ydotool click 0x42";
        release = "spawn ydotool click 0x82";
        repeat = false;
      };
      "Mod+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Mod+Shift+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Mod+Ctrl+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Mod+Alt+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Mod+Shift+Ctrl+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Mod+Shift+Alt+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Mod+Ctrl+Alt+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Mod+Shift+Ctrl+Alt+KP_Multiply" = {
        action = "spawn ydotool mousemove -w -x 0 -y 1";
      };
      "Mod+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Mod+Shift+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Mod+Ctrl+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Mod+Alt+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Mod+Shift+Ctrl+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Mod+Shift+Alt+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Mod+Ctrl+Alt+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
      "Mod+Shift+Ctrl+Alt+KP_Subtract" = {
        action = "spawn ydotool mousemove -w -x 0 -y -1";
      };
    };
    appearance = {
      title_bar = {
        font = lib.mkForce "WenQuanYi WenQuanYi Bitmap Song 12";
        height = lib.mkForce 34;
      };
      corner_radius = lib.mkForce 1;
    };
    colors = {
      border = {
        unfocused = lib.mkForce "#3a3a3a80";
      };
    };
    general = {
      autostart = lib.mkForce [ ];
    };
  };
}
