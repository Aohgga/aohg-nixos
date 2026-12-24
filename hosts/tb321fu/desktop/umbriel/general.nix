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
        action = lib.mkForce "spawn noctalia msg plugin tb321fu/keypad:control all toggle";
        delay_ms = lib.mkForce 400;
        enabled = lib.mkForce true;
      };
    };
  };
}
