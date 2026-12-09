# 共享 umbriel 配置（hjem 模块）：layout
{ config, ... }:
let
  user = config.aohg.primaryUser.name;
in
{
  hjem.users.${user}.programs.umbriel.settings = {
    layout = {
      mode = "stacking";
      gap = 5;
      extent_presets = [ 0.333 0.5 0.667 ];
      new_exits_fullscreen = "all";
      client_maximize = "edges";
      struts = {
        bottom = 0;
        left = 0;
        right = 0;
        top = 0;
      };
      scrolling = {
        default_extent_fraction = 0.5;
        center_underfull_strip = true;
        center_focused = "on_overflow";
        center_on_overview_select = false;
        scroll_step = 60;
      };
      dwindle = {
        preserve_split = false;
        new_toward_cursor = false;
      };
      master = {
        position = "left";
        default_width_fraction = 0.55;
        new_on_top = true;
        new_becomes_master = false;
      };
      stacking = {
        drop_zones = true;
      };
      tabs = {
        default_display = "tabbed";
        new_tab_position = "end";
        wrap_focus = true;
        scroll_switches_tabs = true;
        middle_click_closes = false;
      };
    };
  };
}
