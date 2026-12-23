# 上游 reims-vgpu 的 Linux 预编译归档：reims-ctl、reims-restore、reims-util
# 及其内嵌的 QEMU、guest kext 和固件。
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  gnutls,
  libpng,
  pixman,
  zlib,
  libepoxy,
  glib,
  spice,
  dtc,
  libslirp,
  zstd,
  libseccomp,
  libusb1,
  libgbm,
  gtk3,
  cairo,
  gdk-pixbuf,
  libx11,
  libxkbcommon,
  bzip2,
  alsa-lib,
  libpulseaudio,
  pipewire,
  ncurses,
  udev,
  libselinux,
  libgcc,
  libva,
  vulkan-loader,
  wayland,
  libxext,
  libxrandr,
  libxcursor,
  libxi,
  libxfixes,
  libxscrnsaver,
  libxtst,
  libdecor,
  libglvnd,
  libdrm,
  ...
}:

let
  version = "2026-12-22.6f5b0c8";

  runtimeLibs = [
    wayland
    libxkbcommon
    libx11
    libxext
    libxrandr
    libxcursor
    libxi
    libxfixes
    libxscrnsaver
    libxtst
    libdecor
    libglvnd
    libdrm
    libgbm
    vulkan-loader
    libva
  ];
in
stdenv.mkDerivation {
  pname = "reims-vgpu";
  inherit version;

  src = fetchurl {
    url = "https://github.com/steelbrain/reims-vgpu/releases/download/${version}/reims-vgpu-${version}-linux-x86_64.tar.gz";
    hash = "sha256-Om3I+NWgRmsJXmpXbQJbY4raSzQfzKNkL4X+D+eDUbs=";
  };

  sourceRoot = "reims-vgpu-${version}-linux-x86_64";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    gnutls
    libpng
    pixman
    zlib
    libepoxy
    glib
    spice
    dtc
    libslirp
    zstd
    libseccomp
    libusb1
    libgbm
    gtk3
    cairo
    gdk-pixbuf
    libx11
    libxkbcommon
    bzip2
    alsa-lib
    libpulseaudio
    pipewire
    ncurses
    udev
    libselinux
    libgcc
    libxext
    libxrandr
    libxcursor
    libxi
    libxfixes
    libxscrnsaver
    libxtst
    libdecor
    libglvnd
    libdrm
    libva
    vulkan-loader
    wayland
  ];

  autoPatchelfIgnoreMissingDeps = [
    "libGLES_CM.so.1"
    "libsteam_api.so"
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec $out/bin
    cp -a . $out/libexec/reims-vgpu
    chmod -R u+w $out/libexec/reims-vgpu

    makeWrapper $out/libexec/reims-vgpu/bin/reims-ctl $out/bin/reims-ctl \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}:/run/opengl-driver/lib"

    ln -s $out/libexec/reims-vgpu/bin/reims-restore $out/bin/reims-restore
    ln -s $out/libexec/reims-vgpu/bin/reims-util $out/bin/reims-util

    runHook postInstall
  '';

  meta = {
    description = "Virtual GPU for macOS guests, with reims-ctl and its QEMU";
    homepage = "https://github.com/steelbrain/reims-vgpu";
    license = with lib.licenses; [
      gpl2Plus
      lgpl3Plus
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "reims-ctl";
  };
}
