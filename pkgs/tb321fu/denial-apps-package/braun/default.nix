# 自定义原因：Nixpkgs 没有 Phonewave 的 braun 相机服务，且上游只发布
# Arch Linux ARM 包；这里重新打包，供 Denial 的 Camera 应用通过系统 D-Bus 调用。
# Phonewave's braun camera service, repacked from the Arch Linux ARM build.
# Denial's Camera app talks to org.braun on the system bus.
{ pkgs }:

let
  runtimeLibraryPath = pkgs.lib.makeLibraryPath (
    with pkgs;
    [
      glibc
      libgcc
      libglvnd
      mesa
      vulkan-loader
    ]
  );
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "braun";
  version = "2026.12.16.r17";

  src = pkgs.fetchurl {
    url = "https://packages.denialwm.org/phone/aarch64/braun-2026.12.16.r17-1-aarch64.pkg.tar.zst";
    hash = "sha256-hkAFDys7/+rXOcYFS8RPRHbHPxmk4ajq4zYk08OVb+o=";
  };

  dontUnpack = true;
  dontStrip = true;

  nativeBuildInputs = with pkgs; [
    libarchive
    autoPatchelfHook
    patchelf
  ];

  buildInputs = with pkgs; [
    glibc
    libgcc
    libglvnd
    mesa
    vulkan-loader
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p unpack $out
    ${pkgs.libarchive}/bin/bsdtar -xf "$src" -C unpack
    cp -a unpack/usr/. $out/
    chmod -R u+w $out

    substituteInPlace $out/share/dbus-1/system-services/org.braun.service \
      --replace-fail '/usr/bin/braun' "$out/bin/braun"
    substituteInPlace $out/lib/systemd/system/braun.service \
      --replace-fail '/usr/bin/braun' "$out/bin/braun"

    runHook postInstall
  '';

  postFixup = ''
    for app in $out/bin/braun $out/bin/braunctl; do
      patchelf --add-rpath "${runtimeLibraryPath}" "$app"
    done
  '';

  # autoPatchelfHook's Python environment needs its site-packages explicitly
  # on the path when building under the qemu-user binfmt setup.
  preFixup = ''
    export PYTHONPATH="${
      pkgs.python3.withPackages (ps: [ ps.pyelftools ])
    }/lib/python${pkgs.lib.versions.majorMinor pkgs.python3.version}/site-packages"
  '';

  meta = {
    description = "Phonewave camera service for Denial";
    homepage = "https://github.com/denialwm/phonewave";
    license = pkgs.lib.licenses.mit;
    platforms = [ "aarch64-linux" ];
    mainProgram = "braun";
  };
}
