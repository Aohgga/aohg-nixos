# 共享 umbriel 配置（hjem 模块）：general, environment, events, screencast, hot_corners
{ ... }:
{
  aohg.home.users.aohg.programs.umbriel.settings = {
    general = {
      autostart = [ "echo 'Xft.dpi:154' | xrdb -merge" ];
      mod_key = "Super";
      xwayland = true;
      xwayland_native_resolution = true;
      xwayland_xsettings = true;
      xwayland_primary_output = "eDP-1";
      nvidia_sync_workaround = true;
      show_cheatsheet = false;
      focus_on_activate = false;
      attach_modal_dialogs = false;
      honor_restored_maximize = false;
    };
    environment = {
      ELECTRON_OZONE_PLATFORM_HINT = "auto";
      SDL_VIDEODRIVER = "wayland";
      # 新 triggered 会话里 start-umbriel 会 unset 这几个变量；不补回来，
      # 合成器 spawn 出来的程序（dsh、noctalia、portal 客户端）会没有
      # 桌面/会话类型和 session bus，global shortcuts / portal 就走不通。
      XDG_CURRENT_DESKTOP = "Umbriel";
      XDG_SESSION_DESKTOP = "Umbriel";
      XDG_SESSION_TYPE = "wayland";
      DBUS_SESSION_BUS_ADDRESS = "unix:path=/run/user/1000/bus";
    };
    events = { };
    screencast = {
      disable_dynamic_confirmation = false;
    };
    hot_corners = {
      bottom_left = {
        action = "overview-toggle";
        delay_ms = 500;
        enabled = false;
      };
      bottom_right = {
        action = "spawn notify-send 'Bottom right'";
        delay_ms = 500;
        enabled = false;
      };
      top_left = {
        action = "overview-open";
        delay_ms = 500;
        enabled = true;
      };
      top_right = {
        action = "overview-close";
        delay_ms = 500;
        enabled = false;
      };
    };
  };
}
