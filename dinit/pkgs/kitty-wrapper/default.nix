{ pkgs }:
let
  kittyStart = pkgs.writeShellScript "kitty-dinit-start" ''
    if [ -z "''${XDG_RUNTIME_DIR:-}" ]; then
      export XDG_RUNTIME_DIR=/run/user/$(id -u)
    fi
    if [ -z "''${WAYLAND_DISPLAY:-}" ]; then
      for s in "$XDG_RUNTIME_DIR"/wayland-*; do
        [ -S "$s" ] || continue
        export WAYLAND_DISPLAY="''${s##*/}"
        break
      done
    fi
    if [ -z "''${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ]; then
      export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
    fi
    exec ${pkgs.kitty}/bin/kitty "$@"
  '';
in
pkgs.runCommand "kitty-dinit" { } ''
  mkdir -p $out/bin $out/share/applications $out/share/icons
  ln -s ${kittyStart} $out/bin/kitty
  # 启动器（noctalia 等）从 XDG_DATA_DIRS 里找 .desktop；wrapper 包必须
  # 一并带上这些文件，否则启动器里看不到 kitty。
  ln -s ${pkgs.kitty}/share/applications/kitty.desktop $out/share/applications/kitty.desktop
  ln -s ${pkgs.kitty}/share/applications/kitty-open.desktop $out/share/applications/kitty-open.desktop
  cp -r ${pkgs.kitty}/share/icons/. $out/share/icons/
''
