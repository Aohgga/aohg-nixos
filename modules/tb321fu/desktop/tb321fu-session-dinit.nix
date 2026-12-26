# greetd login for the TB321FU.
#
# The greeter is a dedicated UMBRIEL compositor running the Noctalia Greeter
# client.  A successful login tears that greeter session down and starts
# the user's own UMBRIEL/Noctalia session through start-umbriel, so the desktop
# gets a fresh compositor.  This replaces the old SDDM autologin sequence.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  umbriel = config.programs.umbriel.package;
  noctaliaGreeter = config.services.displayManager.noctalia-greeter.package;

  # Minimal greeter UMBRIEL config: keep only the display settings from
  # aohg's ~/.config/umbriel/config.toml, hide the cursor, and skip Xwayland
  # (the greeter has no X11 clients).  This keeps startup cheap.
  greeterUmbrielConfig = pkgs.writeText "tb321fu-greeter-umbriel.toml" ''
    [general]
    xwayland = false
    show_cheatsheet = false

    [input.keyboard]
    layout = "us"
    model = "pc104"

    [input.cursor]
    hide_timeout_ms = 1

    # The login surface has a single panel; pin touch to it so UMBRIEL's
    # default output selection cannot leave touch unmapped during startup.
    [input.touch]
    enabled = true
    map_to_output = "DSI-1"

    [output.DSI-1]
    enabled = true
    focus_at_startup = true
    min_workspaces = 1
    position = [0, 0]
    scale = 2.0
    transform = "270"
    workspace_axis = "vertical"
    workspaces = "dynamic"

    [output.DSI-1.layout]
    mode = "scrolling"

    [keybinds]
    "Mod+Shift+F12" = "cheatsheet-toggle"
  '';

  # The Noctalia Greeter client owns its touch keyboard and is focused and
  # fullscreen via layer-shell.  Only the client gets a private session bus: UMBRIEL itself
  # stays the direct process greetd terminates, so no orphan compositor keeps
  # the DRM master when the user session starts.
  greeterClientSession = pkgs.writeShellScript "tb321fu-greeter-client-session" ''
    set -eu

    export XDG_CURRENT_DESKTOP=umbriel
    export XDG_SESSION_DESKTOP=umbriel
    export XDG_SESSION_TYPE=wayland
    "${noctaliaGreeter}/bin/noctalia-greeter" || true
  '';

  greeterClient = pkgs.writeShellScript "tb321fu-greeter-client" ''
    set -eu

    # The early launcher below normally wins this lock as soon as the Wayland
    # socket exists; UMBRIEL's -s invocation is only the fallback if it did not.
    exec 9>"$XDG_RUNTIME_DIR/tb321fu-greeter-client.lock"
    if ! "${pkgs.util-linux}/bin/flock" -n 9; then
      exit 0
    fi

    "${pkgs.dbus}/bin/dbus-run-session" -- "${greeterClientSession}" || true

    # The Noctalia greeter also quits after a successful login; greetd
    # terminates UMBRIEL itself first.  This handles a crashed greeter.
    "${umbriel}/bin/umbriel" msg session-quit skip-confirmation \
      >/dev/null 2>&1 || true
  '';

  # Start the clients as soon as UMBRIEL has created its Wayland socket,
  # instead of waiting for the compositor's whole startup to finish.  The
  # clients block on their first Wayland roundtrip until UMBRIEL enters its
  # event loop, but their libraries, D-Bus and UI can initialize in parallel.
  greeterLauncher = pkgs.writeShellScript "tb321fu-greeter-launcher" ''
    set -eu

    runtime="''${XDG_RUNTIME_DIR:?}"
    parent="''${1:?}"

    # Ignore sockets that were already present before UMBRIEL started.
    before=" "
    for socket in "$runtime"/wayland-*; do
      if [ -S "$socket" ]; then
        before="$before''${socket##*/} "
      fi
    done

    tries=0
    while kill -0 "$parent" 2>/dev/null; do
      for socket in "$runtime"/wayland-*; do
        [ -S "$socket" ] || continue
        name="''${socket##*/}"
        case "$before" in
          *" $name "*) continue ;;
        esac
        export WAYLAND_DISPLAY="$name"
        exec "${greeterClient}"
      done
      tries=$((tries + 1))
      if [ "$tries" -ge 1000 ]; then
        exit 1
      fi
      "${pkgs.coreutils}/bin/sleep" 0.01
    done
  '';

  greeterStart = pkgs.writeShellScript "tb321fu-greeter-start" ''
    set -eu

    # 记录 greeter 会话开始时间，供 boottime 计算启动耗时。
    if [ -w /run/boot/greeter ] && [ ! -s /run/boot/greeter ]; then
      read -r _boot_uptime _ < /proc/uptime 2>/dev/null \
        && echo "$_boot_uptime" > /run/boot/greeter || true
    fi

    # Fcitx5 belongs to aohg's session; the greeter does not use it.
    unset XMODIFIERS GTK_IM_MODULE QT_IM_MODULE QT_IM_MODULES SDL_IM_MODULE GLFW_IM_MODULE INPUT_METHOD

    export XDG_CURRENT_DESKTOP=umbriel
    export XDG_SESSION_DESKTOP=umbriel
    export XDG_SESSION_TYPE=wayland
    export XDG_DATA_DIRS="/run/current-system/sw/share''${XDG_DATA_DIRS:+:$XDG_DATA_DIRS}"
    export XDG_CONFIG_DIRS="/etc/xdg''${XDG_CONFIG_DIRS:+:$XDG_CONFIG_DIRS}"

    "${greeterLauncher}" "$$" &
    exec "${umbriel}/bin/umbriel" \
      -c /etc/greetd/umbriel.toml \
      -s "${greeterClient}"
  '';
in
{
  services.displayManager.noctalia-greeter = {
    enable = true;
    cursorTheme = {
      name = "Bibata-Modern-Ice";
      package = pkgs.bibata-cursors;
    };
    settings = {
      cursor.size = 20;
      output.refresh_rate = "DSI-1:60.000";
    };
  };

  services.greetd.settings.default_session.command = greeterStart;

  services.getty.ttys = [
    "tty2"
    "tty3"
    "tty4"
    "tty5"
    "tty6"
  ];

  environment.etc."greetd/umbriel.toml".source = greeterUmbrielConfig;

  services.accounts-daemon.enable = true;

  users.users.greeter = {
    home = "/var/lib/greeter";
    createHome = true;
    extraGroups = [
      "video"
      "render"
      "input"
    ];
  };

}
