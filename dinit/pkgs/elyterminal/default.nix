# ELYTerminal 官方 Linux 预编译包（tar.gz）的 Nix 封装。
#
# 上游没有源码构建依赖的 Nix 表达式，只发预编译 tarball；这里保留 tarball
# 布局（二进制 + desktop + 图标 + man + licenses），由 autoPatchelf 修正
# ELF interpreter，并把 GPUI 运行时 dlopen 的库放进 LD_LIBRARY_PATH。
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  libxkbcommon,
  libxcb,
  libX11,
  libglvnd,
  gcc-unwrapped,
  vulkan-loader,
  wayland,
  fontconfig,
  freetype,
  dbus,
}:

let
  version = "0.2.9";
  runtimeLibs = [
    libxkbcommon
    libxcb
    libX11
    libglvnd
    vulkan-loader
    wayland
    fontconfig
    freetype
    dbus
    (lib.getLib gcc-unwrapped)
  ];
in
stdenv.mkDerivation {
  pname = "elyterminal";
  inherit version;

  src = fetchurl {
    url = "https://github.com/ELY-Open-Source/ELYTerminal/releases/download/v${version}/ELYTerminal-${version}-linux-x86_64.tar.gz";
    hash = "sha256-pD+/x0a0TgDx65JgIBcCqLY8vwxRaNDaBUvfBjjQWXM=";
  };

  sourceRoot = "ELYTerminal-${version}-linux-x86_64";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    libxkbcommon
    libxcb
    libglvnd
    vulkan-loader
    wayland
    fontconfig
    freetype
    dbus
    (lib.getLib gcc-unwrapped)
  ];

  # tarball 已经是构建产物。
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 elyterminal $out/bin/elyterminal
    install -Dm644 com.zacharyzhang.elyterminal.desktop \
      $out/share/applications/com.zacharyzhang.elyterminal.desktop
    install -Dm644 com.zacharyzhang.elyterminal.svg \
      $out/share/icons/hicolor/scalable/apps/com.zacharyzhang.elyterminal.svg
    install -Dm644 elyterminal.1.gz $out/share/man/man1/elyterminal.1.gz

    mkdir -p $out/share/licenses/elyterminal
    cp -r licenses/. $out/share/licenses/elyterminal/

    runHook postInstall
  '';

  postFixup = ''
    # libEGL、libvulkan、libwayland-* 是 GPUI 运行时 dlopen 的，不在 NEEDED
    # 里；autoPatchelf 管不到，只能显式放进包装器的库路径。
    wrapProgram $out/bin/elyterminal \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath runtimeLibs}
  '';

  meta = {
    description = "A terminal for macOS, Windows and Linux, in Rust on GPUI";
    homepage = "https://github.com/ELY-Open-Source/ELYTerminal";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "elyterminal";
  };
}
