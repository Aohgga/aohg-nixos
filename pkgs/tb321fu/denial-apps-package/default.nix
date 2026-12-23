# 自定义原因：上游只发布 Arch Linux ARM 的 denial-apps 包，Nixpkgs 没有这些
# GPUI 应用；这里用 fetchurl 重新打包，供 Denial 桌面使用 Phonewave 服务。
{ pkgs }:

let
  inherit (pkgs) lib;

  # The GPUI apps come from Arch Linux ARM builds of denial-apps. They load
  # EGL/Vulkan/Wayland libraries at runtime (dlopen), so those directories are
  # added to every binary in postFixup.
  runtimeLibraryPath = lib.makeLibraryPath (
    with pkgs;
    [
      libglvnd
      mesa
      vulkan-loader
      wayland
      libxkbcommon
      libgcc
      fontconfig
      glib
    ]
  );

  # denial-apps has no GitHub release with Arch packages; the official
  # package repository is the upstream binary source.
  sources = [
    (pkgs.fetchurl {
      url = "https://packages.denialwm.org/phone/aarch64/denial-app-calls-2026.12.18.r183-1-aarch64.pkg.tar.zst";
      hash = "sha256-EpfAlNQUoAu2Avozi9wE9MFAT0/fCPkOIHRh6Ov1Tdk=";
    })
    (pkgs.fetchurl {
      url = "https://packages.denialwm.org/phone/aarch64/denial-app-camera-2026.12.18.r183-1-aarch64.pkg.tar.zst";
      hash = "sha256-V0FxopIRHvuZo2cUUNZTQnLGExr8Pg3L1VXbBN4EkUA=";
    })
    (pkgs.fetchurl {
      url = "https://packages.denialwm.org/phone/aarch64/denial-app-messages-2026.12.18.r183-1-aarch64.pkg.tar.zst";
      hash = "sha256-vRAkgcAtxE46lXrOhjoJe5xOMplzzOxuzLs599CFtcU=";
    })
    (pkgs.fetchurl {
      url = "https://packages.denialwm.org/phone/aarch64/denial-app-sensors-2026.12.18.r183-1-aarch64.pkg.tar.zst";
      hash = "sha256-fGJAC0p5G4ir5c7zWWLrODNW/yJC+oTaErwmovKbmkU=";
    })
  ];
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "denial-apps";
  version = "2026.12.18.r183";
  dontUnpack = true;
  dontStrip = true;

  nativeBuildInputs = with pkgs; [
    libarchive
    autoPatchelfHook
    patchelf
  ];
  buildInputs = with pkgs; [
    fontconfig
    glib
    libgcc
    libglvnd
    libxkbcommon
    mesa
    vulkan-loader
    wayland
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p unpack $out
    for pkg in ${lib.concatStringsSep " " sources}; do
      ${pkgs.libarchive}/bin/bsdtar -xf "$pkg" -C unpack
    done
    cp -a unpack/usr/. $out/
    chmod -R u+w $out

    # The package's launchers point at /usr/lib/denial-apps and its notifier at
    # the same path. Point them at this store path.
    substituteInPlace $out/share/applications/*.desktop \
      --replace-fail '/usr/lib/denial-apps/' "$out/lib/denial-apps/"
    substituteInPlace $out/lib/systemd/user/messages-notifier.service \
      --replace-fail '/usr/lib/denial-apps/messages-notifier' \
      "$out/lib/denial-apps/messages-notifier"

    runHook postInstall
  '';

  preFixup = ''
    export PYTHONPATH="${
      pkgs.python3.withPackages (ps: [ ps.pyelftools ])
    }/lib/python${pkgs.lib.versions.majorMinor pkgs.python3.version}/site-packages"
  '';

  appendRunpaths = runtimeLibraryPath;

  postFixup = ''
    for app in $out/lib/denial-apps/*; do
      if [ -f "$app" ]; then
        patchelf --add-rpath "${runtimeLibraryPath}" "$app"
      fi
    done
  '';

  meta = {
    description = "Denial Calls, Camera, Messages and Sensors applications";
    homepage = "https://github.com/denialwm/denial-apps";
    license = lib.licenses.gpl3Plus;
    platforms = [ "aarch64-linux" ];
  };
}
