# TB321FU：umbriel 覆盖——general, hot_corners。
{ config, lib, ... }:
{
  aohg.home.users.${config.aohg.home.primaryUser}.programs.umbriel.settings = {
    general = {
      autostart = lib.mkForce [
        "echo 'Xft.dpi:192' | xrdb -merge"
        "antimicrox --tray --eventgen uinput"
      ];
      nvidia_sync_workaround = lib.mkForce false;
      xwayland_primary_output = lib.mkForce "DSI-1";
    };
    hot_corners = {
      bottom_right = {
        action = lib.mkForce "spawn tb321fu-keypad";
        delay_ms = lib.mkForce 400;
        enabled = lib.mkForce true;
      };
    };
    # 键盘开合由 UMBRIEL 在合成器侧做 layer fade，客户端不再逐帧重绘。
    # UMBRIEL 只提供全局 layer 动画，因此这会同时作用于 tb321fu 的其他 layer surface。
    animation.layers = {
      enabled = true;
      duration_ms = 200;
    };
  };
}
