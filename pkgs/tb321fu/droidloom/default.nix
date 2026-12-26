# 自定义原因：Droidloom 只发布 Arch Linux ARM 包，Nixpkgs 没有该 Android
# 容器/运行时包；这里重新打包，并额外处理 Android 应用镜像和 FHS 运行环境。
{
  pkgs,
  gapps ? false,
}:

let
  inherit (pkgs) lib;

  baseArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-base-0.1.0-49-aarch64.pkg.tar.zst";
    hash = "sha256-QHEqbrG8xFHIxL3SylspUfhF0EHEdGpLsqB7Mlm0lHM=";
  };
  runtimeArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-runtime-0.1.0-74-aarch64.pkg.tar.zst";
    hash = "sha256-lhTSBozN8MUachBORQLWLMo11fKoeI+adxPlKm6wDAY=";
  };
  imageArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-image-0.1.0-74-aarch64.pkg.tar.zst";
    hash = "sha256-hv/mCokIjivHLZjLJirgsep4DtcDCJYDrA6jZuz6OY0=";
  };
  guiArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-gui-0.1.0-74-aarch64.pkg.tar.zst";
    hash = "sha256-PCRAdM5rABaE0/Tb6EH6YWx5Sw3SXqhMS3v6+dHVQnU=";
  };

  # AArch64 Google apps package from the same upstream release (base/gapps
  # stay at the 49 generation; runtime, image and gui are 74).
  gappsArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-gapps-4.9.20260513-49-aarch64.pkg.tar.zst";
    hash = "sha256-bGltF2d2358Ocm2gh9J4aeUsZ0jUN9z8JkUqkerw1og=";
  };
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "droidloom";
  version = "0.1.0-74";
  dontUnpack = true;
  dontStrip = true;
  dontPatchELF = true;
  dontPatchShebangs = true;
  dontAutoPatchelf = true;

  # Upstream currently publishes the NixOS flake only for x86_64, while the
  # Arch Linux ARM packages are available for aarch64. Repackage that set for
  # NixOS. The base package is 0.1.0-49 for aarch64; image/runtime/gui are -73.
  nativeBuildInputs = with pkgs; [
    libarchive
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = with pkgs; [
    fontconfig
    glib
    libdrm
    libgbm
    libgcc
    libxkbcommon
    mesa
    pipewire
    polkit
    systemd
    vulkan-loader
    wayland
  ];
  runtimeDependencies = with pkgs; [
    fontconfig
    vulkan-loader
    wayland
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out
    for archive in ${baseArchive} ${runtimeArchive} ${imageArchive} ${guiArchive} ${lib.optionalString gapps "${gappsArchive}"}; do
      ${pkgs.libarchive}/bin/bsdtar -xf "$archive" -C $out --strip-components=1 usr
    done
    chmod -R u+w $out

    rm -rf $out/share/libalpm

    # The service units assume an FHS /usr layout. Point the host executables
    # at the store; Droidloom's own /usr/lib/droidloom and /usr/share/droidloom
    # mounts are set up by modules/droidloom.nix.
    # /usr/bin/env is used by the optional before-start ExecStartPre.  Map it
    # to coreutils before the generic /usr/bin/ rewrite, otherwise it becomes
    # $out/bin/env (which does not exist) and systemd logs status=203/EXEC.
    sed -i "s|/usr/bin/env|${pkgs.coreutils}/bin/env|g; s|/usr/bin/systemctl|${pkgs.systemd}/bin/systemctl|g; s|/usr/bin/|$out/bin/|g" \
      $out/lib/systemd/*/*.service

    runHook postInstall
  '';

  postFixup = ''
    autoPatchelf $out/bin $out/lib/droidloom/droidloom-package-helper $out/bin/droidloom-gui
    wrapProgram $out/bin/droidloom-gui --prefix PATH : "$out/bin"
  '';

  preFixup = ''
    export PYTHONPATH="${
      pkgs.python3.withPackages (ps: [ ps.pyelftools ])
    }/lib/python${pkgs.lib.versions.majorMinor pkgs.python3.version}/site-packages"
  '';

  meta = {
    description = "Droidloom: Android apps in native Wayland windows";
    homepage = "https://github.com/denialwm/droidloom";
    license = lib.licenses.gpl3Plus;
    platforms = [ "aarch64-linux" ];
    mainProgram = "droidloomctl";
  };
}
