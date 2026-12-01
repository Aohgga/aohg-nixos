# 共享 umbriel 配置（hjem 模块）：appearance, colors
{ ... }:
{
  programs.umbriel.settings = {
    appearance = {
      prefer_no_csd = true;
      border_width = 1;
      outer_border_width = 0;
      drag_opacity = 1;
      opaque_fullscreen = true;
      blur = {
        enabled = true;
        optimized = true;
        passes = 3;
        radius = 6;
        noise = 0.01;
        brightness = 0.9;
        contrast = 0.9;
        saturation = 1.1;
      };
      shadow = {
        enabled = true;
        softness = 10;
        offset_x = 2;
        offset_y = 2;
      };
      tab_bar = {
        style = "titles";
        position = "left";
        height = 6;
        font = "sans 10";
        padding = 8;
        tab_gap = 2;
        gap = -1;
        corner_radius = -1;
        title_format = "{}";
        title_align = "center";
        visible = true;
        hide_when_single = true;
        max_tabs = 0;
        overflow = "scroll";
      };
      title_bar = {
        mode = "negotiated";
        title_align = "center";
        button_position = "right";
        buttons = [
          "minimize"
          "maximize"
          "close"
        ];
        button_size = 19;
        button_gap = 13;
        button_padding = 13;
        button_corner_radius = -1;
        button_glyph = "always";
        button_glyph_size = 8;
        button_glyph_stroke = -1;
        button_background = false;
        font = "苹方-简 中黑体 10";
        height = 32;
      };
      corner_radius = 13;
    };
    colors = {
      border = {
        focused = "#3a3a3aff";
        unfocused = "#3a3a3aff";
      };
      overview = {
        background_tint = "#10101400";
        workspace_background = "#00000000";
      };
      title_bar = {
        close = "#26262633";
        close_glyph = "#d0cfcaFF";
        close_glyph_hover = "#d0cfcaFF";
        maximize = "#26262633";
        maximize_glyph = "#d0cfcaFF";
        maximize_glyph_hover = "#d0cfcaFF";
        minimize = "#26262633";
        minimize_glyph = "#d0cfcaFF";
        minimize_glyph_hover = "#d0cfcaFF";
      };
    };
  };
}
