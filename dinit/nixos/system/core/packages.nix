# 应用模块和两个主机共用的软件包辅助定义。
{ pkgs, ... }:
let
  # aohg overlay（zen-browser、mpv + 脚本、bookokrat、mouselook 等）
  aohgPkgs = pkgs.extend (import ../../../pkgs);

  # 在合成器环境之外启动的 kitty（普通 getty、dinit 子进程等）
  # 没有 WAYLAND_DISPLAY，会回退到 X11 并失败；这里自动为
  # 当前 uid 找到正在运行的 Wayland socket。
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

  kittyWrapper = pkgs.runCommand "kitty-dinit" { } ''
    mkdir -p $out/bin $out/share/applications $out/share/icons
    ln -s ${kittyStart} $out/bin/kitty
    # 启动器（noctalia 等）从 XDG_DATA_DIRS 里找 .desktop；wrapper 包必须
    # 一并带上这些文件，否则启动器里看不到 kitty。
    ln -s ${pkgs.kitty}/share/applications/kitty.desktop $out/share/applications/kitty.desktop
    ln -s ${pkgs.kitty}/share/applications/kitty-open.desktop $out/share/applications/kitty-open.desktop
    cp -r ${pkgs.kitty}/share/icons/. $out/share/icons/
  '';

  kittenWrapper = pkgs.runCommand "kitten-dinit" { } ''
    mkdir -p $out/bin
    ln -s ${pkgs.kitty}/bin/kitten $out/bin/kitten
  '';

  mihomoPkg = pkgs.mihomo;

  lucioleSrc = (import ../../../.tack).luciole.outPath;
  luciolePkg = pkgs.callPackage (lucioleSrc + "/nix/package.nix") {
    buildRevision = "5faaa0f4b79634784708ebe42493fc8dab3a4cc8";
  };

  wlKbptr = pkgs.wl-kbptr.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ../../../modules/local/desktop/input/wl-kbptr/label-tweaks.patch ];
  });

  zen-browser = aohgPkgs.zen-browser;

  steamPkg = pkgs.steam;
  # cursor-bgra 补丁修复录屏时光标颜色错乱（xdg-desktop-portal-umbriel
  # 发送的是 BGRA/BGRx，而 GL 上传按 RGBA 处理）。
  gpuRecorderPkg = pkgs.gpu-screen-recorder.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ../../../nixos/apps/AudioVideo/gpu-screen-recorder/cursor-bgra.patch ];
  });
  jellyfinPkg = pkgs.jellyfin;
  appimageSrc = (import ../../../.tack)."appimage-manager".outPath;
  noctaliaSrc = (import ../../../.tack).noctalia.outPath;
  appimageManagerPkg = pkgs.callPackage (appimageSrc + "/nix/package.nix") {
    inherit noctaliaSrc;
  };


  # 共享提示符/健康检查脚本使用的 ANSI 转义字符。
  esc = builtins.fromJSON ''"\u001b"'';

  # 解密后的 agenix 密文树（由本仓库所有主机共享）
  agenixSecrets = builtins.path {
    path = ../../../secrets;
    name = "agenix-secrets";
  };
in
{
  _module.args = {
    inherit agenixSecrets aohgPkgs mihomoPkg esc lucioleSrc luciolePkg wlKbptr zen-browser steamPkg gpuRecorderPkg jellyfinPkg appimageManagerPkg kittyWrapper kittenWrapper;
  };
}
