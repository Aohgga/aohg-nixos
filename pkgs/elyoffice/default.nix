# ElyOffice 0.1.23 官方 Arch Linux 包（x86_64 / aarch64）的 Nix 封装。
#
# 上游 Linux 预编译产物只有 AppImage / deb / rpm / Arch 包；这里用 Arch
# 包（内含 /opt/ely-office 的完整运行时），放进 buildFHSEnv 里运行，避免
# 逐个 patchelf LibreOffice/MuPDF 的大量 ELF，也不依赖 nix-ld。
{
  lib,
  stdenv,
  fetchurl,
  zstd,
  buildFHSEnv,
  symlinkJoin,
  runCommand,
  writeShellScript,
  dbus,
  fontconfig,
  freetype,
  libglvnd,
  vulkan-loader,
  wayland,
  libxkbcommon,
  libxcb,
  libx11,
  libxext,
  libxrender,
  libxi,
  libxcursor,
  libxrandr,
  alsa-lib,
  libpulseaudio,
  krb5,
  libxml2,
  libxslt,
  curl,
  lcms2,
  nss,
  nspr,
  pixman,
  librdf_raptor2,
  librdf_rasqal,
  librdf_redland,
  cups,
  zenity,
  glib,
  gtk3,
  pango,
  cairo,
  gdk-pixbuf,
  zlib,
  openssl,
  libdrm,
  mesa,
}:

let
  pname = "elyoffice";
  version = "0.1.23";

  sources = {
    aarch64-linux = {
      archive = "aarch64";
      hash = "sha256-vzVXDh/vRf35aXeHFaiMzotnihZF1oTTMuH0w+pZDEE=";
    };
    x86_64-linux = {
      archive = "x86_64";
      hash = "sha256-Wp9iTYh5RTb45okolxlCL5yA6hFt2Zo0I9hJzU7leBI=";
    };
  };
  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "elyoffice: unsupported system ${stdenv.hostPlatform.system}");

  arch = stdenv.mkDerivation {
    pname = "${pname}-bin";
    inherit version;

    src = fetchurl {
      url = "https://github.com/ELY-Open-Source/ElyOffice/releases/download/v${version}/ely-office-${version}-1-${source.archive}.pkg.tar.zst";
      inherit (source) hash;
    };

    nativeBuildInputs = [ zstd ];

    unpackPhase = ''
      runHook preUnpack
      mkdir root
      zstd -dc "$src" | tar -xf - -C root
      runHook postUnpack
    '';

    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -a root/opt root/usr $out/
      runHook postInstall
    '';

    meta = {
      description = "Ely Office Arch Linux package payload";
      homepage = "https://github.com/ELY-Open-Source/ElyOffice";
      license = lib.licenses.mit;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      platforms = builtins.attrNames sources;
    };
  };

  dispatch = writeShellScript "elyoffice-dispatch" ''
    case "''${1:-}" in
      ely-doc|ely-table|ely-show|ely-pdf|ely-mail|ely-tree|ely-mark)
        app="$1"
        shift
        ;;
      *)
        app=ely-doc
        ;;
    esac
    exec "/opt/ely-office/$app/bin/$app" "$@"
  '';

  fhs = buildFHSEnv {
    name = pname;

    targetPkgs = pkgs: [
      dbus
      fontconfig
      freetype
      libglvnd
      vulkan-loader
      wayland
      libxkbcommon
      libxcb
      libx11
      libxext
      libxrender
      libxi
      libxcursor
      libxrandr
      alsa-lib
      libpulseaudio
      krb5
      libxml2
      libxslt
      curl
      lcms2
      nss
      nspr
      pixman
      librdf_raptor2
      librdf_rasqal
      librdf_redland
      cups
      zenity
      glib
      gtk3
      pango
      cairo
      gdk-pixbuf
      zlib
      openssl
      libdrm
      mesa
    ];

    extraBuildCommands = ''
      mkdir -p $out/opt
      ln -sfn ${arch}/opt/ely-office $out/opt/ely-office
    '';

    runScript = "${dispatch}";
  };

  desktop = runCommand "${pname}-desktop-${version}" { } ''
    mkdir -p $out/share/applications $out/share/icons/hicolor/512x512/apps
    cp ${arch}/usr/share/applications/ely-*.desktop $out/share/applications/
    cp ${arch}/usr/share/icons/hicolor/512x512/apps/ely-*.png \
      $out/share/icons/hicolor/512x512/apps/

    for app in ely-doc ely-table ely-show ely-pdf ely-mail ely-tree ely-mark; do
      substituteInPlace "$out/share/applications/$app.desktop" \
        --replace "Exec=$app" "Exec=elyoffice $app"
    done
  '';
in
symlinkJoin {
  name = "${pname}-${version}";
  paths = [
    fhs
    desktop
  ];

  meta = {
    description = "Ely Office: offline desktop apps for documents, sheets, slides, PDF, Git and Markdown";
    homepage = "https://github.com/ELY-Open-Source/ElyOffice";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames sources;
    mainProgram = pname;
  };

  passthru = {
    inherit version;
    src = arch.src;
  };
}
