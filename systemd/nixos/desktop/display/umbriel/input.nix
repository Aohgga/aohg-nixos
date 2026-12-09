# 共享 umbriel 配置（hjem 模块）：input
{ config, ... }:
let
  user = config.aohg.primaryUser.name;
in
{
  hjem.users.${user}.programs.umbriel.settings = {
    input = {
      keyboard = {
        layout = "";
        variant = "";
        options = "";
        model = "";
        repeat_rate = 50;
        repeat_delay = 300;
        numlock_toggle = true;
        track_layout = "global";
      };
      touchpad = {
        enabled = true;
        tap = true;
        tap_and_drag = true;
        accel_profile = "adaptive";
        click_method = "clickfinger";
        disable_on_external_mouse = false;
        disable_while_typing = true;
        natural_scroll = true;
        scroll_factor = 1.5;
        sensitivity = 0.5;
      };
      mouse = {
        natural_scroll = false;
        left_handed = false;
        accel_profile = "adaptive";
        sensitivity = 0.0;
        scroll_button = "MouseBack";
        scroll_button_lock = false;
      };
      focus = {
        follows_mouse = "off";
        follows_mouse_max_scroll = 0.5;
        hover_raises = true;
      };
      cursor = {
        theme = "Bibata-Modern-Ice";
        size = 20;
        hardware_cursor = true;
        follows_focus = false;
        hide_when_typing = true;
        hide_timeout_ms = 0;
      };
      client_window_drag = true;
      window_drag_toggle = "none";
      mod_right_double_click = "none";
      middle_click_paste = false;
      drag_edge_scroll = {
        enabled = true;
        trigger_zone = 30;
        delay_ms = 100;
        max_speed = 1500.0;
      };
    };
  };
}
