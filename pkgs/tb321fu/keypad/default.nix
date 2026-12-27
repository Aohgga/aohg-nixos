# 独立 Wayland 屏幕键盘：原生 layer-shell + wl_shm + Cairo/Pango + 直接 uinput。
{ lib, stdenv, pkg-config, wayland, wayland-scanner, wayland-protocols, wlr-protocols, glib, pango, cairo, fontconfig, freetype, json-glib, noctalia }:
stdenv.mkDerivation {
  pname = "tb321fu-keypad";
  version = "0.1.0";
  src = ./.;

  nativeBuildInputs = [ pkg-config wayland-scanner ];
  buildInputs = [ wayland wayland-protocols wlr-protocols glib.dev glib.out pango cairo fontconfig freetype json-glib noctalia ];

  buildPhase = ''
    runHook preBuild
    wayland-scanner client-header \
      ${wlr-protocols}/share/wlr-protocols/unstable/wlr-layer-shell-unstable-v1.xml \
      wlr-layer-shell-unstable-v1-client-protocol.h
    wayland-scanner private-code \
      ${wlr-protocols}/share/wlr-protocols/unstable/wlr-layer-shell-unstable-v1.xml \
      wlr-layer-shell-unstable-v1-protocol.c
    wayland-scanner client-header \
      ${wayland-protocols}/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml \
      xdg-shell-client-protocol.h
    wayland-scanner private-code \
      ${wayland-protocols}/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml \
      xdg-shell-protocol.c
    $CC $(pkg-config --cflags wayland-client) \
      -c wlr-layer-shell-unstable-v1-protocol.c -o wlr-layer-shell-unstable-v1-protocol.o
    $CC $(pkg-config --cflags wayland-client) \
      -c xdg-shell-protocol.c -o xdg-shell-protocol.o
    $CXX -std=gnu++20 -O2 -Wall -I. \
      $(pkg-config --cflags wayland-client glib-2.0 gio-2.0 pango pangocairo cairo fontconfig freetype2 json-glib-1.0) \
      main.cpp wlr-layer-shell-unstable-v1-protocol.o xdg-shell-protocol.o -o tb321fu-keypad \
      $(pkg-config --libs wayland-client glib-2.0 gio-2.0 pango pangocairo cairo fontconfig freetype2 json-glib-1.0) -lm
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 tb321fu-keypad $out/bin/tb321fu-keypad
    install -Dm644 style.css.example $out/share/tb321fu-keypad/style.css.example
    install -Dm644 ${noctalia}/share/noctalia/assets/fonts/noctalia-tabler.ttf $out/share/tb321fu-keypad/noctalia-tabler.ttf
    runHook postInstall
  '';

  meta = with lib; {
    description = "Standalone Wayland on-screen keyboard for tb321fu";
    license = licenses.mit;
    platforms = platforms.linux;
    mainProgram = "tb321fu-keypad";
  };
}
