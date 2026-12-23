# 自定义原因：Nixpkgs 的 Steam 面向 x86，而 TB321FU 是 ARM64 设备；这里创建
# 自定义包装，在 FHS 环境中运行 Valve 的 ARM64 客户端，并按需下载客户端文件。
# Valve's ARM64 Steam client, installed from Valve on first start.
#
# The client is an X11/glibc program and downloads its own GTK 2 runtime
# libraries.  Run it in an FHS environment so those libraries and the client's
# own bundled loaders see the glibc layout and library names they expect.
# Nothing of Valve's is packaged: steam-bootstrap fetches and verifies it.
{
  pkgs,
  lib,
  extraEnv ? { },
  extraLibraries ? pkgs: [ ],
  extraPkgs ? pkgs: [ ],
  extraProfile ? "",
  extraBwrapArgs ? [ ],
}:
let
  # steamclient.so links against libnm (NetworkManager) for its network
  # status. The full networkmanager package would pull its daemons and
  # helpers into the FHS, so only expose the shared library.
  libnm = pkgs.runCommand "libnm-shared" { } ''
    mkdir -p $out/lib
    cp -a ${pkgs.networkmanager}/lib/libnm.so* $out/lib/
  '';

  files = pkgs.stdenvNoCC.mkDerivation {
    pname = "tb321fu-steam-files";
    version = "1";
    src = ./.;
    installPhase = ''
      install -Dm755 steam "$out/bin/steam"
      install -Dm755 steam-bootstrap "$out/lib/tb321fu-steam/steam-bootstrap"
      install -Dm644 steam.desktop "$out/share/applications/steam.desktop"
    '';
  };
in
let
  base = pkgs.buildFHSEnv {
    pname = "tb321fu-steam";
    version = "1";
    executableName = "steam";

    targetPkgs =
      ps:
      (with ps; [
        files
        python3
        curl
        cacert
        glibc.bin
        coreutils
        util-linux
        procps
        lsof
        file
        which
        dbus
        bubblewrap
        fuse3
        xdg-utils
        zenity
        pciutils
        libusb1
        libgudev
        udev
        gnutls
        libnm
        pipewire
        libva
        libgbm
        expat
        libssh2
        zstd
        brotli
        libvdpau
        libasyncns
        libsndfile
        SDL2
        openal
        libpulseaudio
        alsa-lib
        at-spi2-core
        cairo
        cups
        fontconfig
        freetype
        gdk-pixbuf
        glib
        gsettings-desktop-schemas
        ibus
        libdrm
        libglvnd
        libnotify
        libxkbcommon
        mesa
        nss
        nspr
        pango
        vulkan-loader
        zlib
        openssl
        libxml2
        libpng
        libjpeg
        libtiff
        libxshmfence
        libx11
        libxcomposite
        libxcursor
        libxdamage
        libxext
        libxfixes
        libxi
        libxinerama
        libxrandr
        libxrender
        libxtst
        libxscrnsaver
        libxxf86vm
        libxcb
        libsm
        libice
        gcc-unwrapped.lib
      ])
      ++ (extraPkgs ps)
      ++ (extraLibraries ps);

    # Python's urllib (steam-bootstrap) needs the CA bundle.
    profile = ''
      export SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
    ''
    + lib.concatStringsSep "\n" (
      lib.mapAttrsToList (n: v: "export ${n}=${lib.escapeShellArg (toString v)}") extraEnv
    )
    + "\n"
    + extraProfile;

    # Steam downloads its own runtime; run the launcher script installed from
    # tb321fu-steam-files above.
    runScript = "/usr/bin/steam";

    # Steam's FEX compatibility tool looks for the x86 root at this host path.
    # Make the host directory visible inside the FHS, and create the mount point
    # so the bind is valid before denial-fex-guestos has downloaded the image.
    extraBuildCommands = ''
      mkdir -p $out/usr/share/guestos/fex-mesa
    '';
    extraBwrapArgs = [
      "--ro-bind"
      "/usr/share/guestos/fex-mesa"
      "/usr/share/guestos/fex-mesa"
    ]
    ++ extraBwrapArgs;

    extraInstallCommands = ''
      install -Dm644 ${./steam.desktop} "$out/share/applications/steam.desktop"
    '';

    meta = {
      description = "Valve's ARM64 Steam client (launcher and bootstrap)";
      license = pkgs.lib.licenses.mit;
      platforms = [ "aarch64-linux" ];
    };
  };

in
base
// {
  # 官方 programs.steam 模块会为自定义包注入依赖，并访问 .run。
  run = base;
}
