# 共享 umbriel 配置（hjem 模块）：input
{ ... }:
{
  programs.umbriel.settings = {
    input = {
      client_window_drag = true;
      middle_click_paste = false;
      window_drag_toggle = "none";
      cursor = {
        follows_focus = false;
        hardware_cursor = true;
        hide_timeout_ms = 0;
        hide_when_typing = true;
        size = 20;
        theme = "Bibata-Modern-Ice";
      };
      drag_edge_scroll = {
        delay_ms = 100;
        enabled = true;
        max_speed = 1500.0;
        trigger_zone = 30;
      };
      focus = {
        follows_mouse = "off";
        follows_mouse_max_scroll = 0.5;
      };
      keyboard = {
        layout = "";
        numlock_toggle = true;
        options = "";
        repeat_delay = 300;
        repeat_rate = 50;
        track_layout = "global";
        variant = "";
      };
      mouse = {
        accel_profile = "adaptive";
        natural_scroll = false;
        scroll_button = "MouseBack";
        scroll_button_lock = false;
        scroll_wheel_step = 60;
        sensitivity = 0.0;
      };
      touchpad = {
        accel_profile = "adaptive";
        click_method = "clickfinger";
        disable_on_external_mouse = false;
        disable_while_typing = true;
        natural_scroll = true;
        scroll_factor = 1.5;
        sensitivity = 0.5;
        tap = true;
      };
    };
  };
}
