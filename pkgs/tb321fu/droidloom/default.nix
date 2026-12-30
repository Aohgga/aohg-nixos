# 自定义原因：Droidloom 只发布 Arch Linux ARM 包，Nixpkgs 没有该 Android
# 容器/运行时包；这里重新打包，并额外处理 Android 应用镜像和 FHS 运行环境。
{
  pkgs,
  gapps ? false,
  microg ? false,
}:

assert !(gapps && microg);

let
  inherit (pkgs) lib;

  baseArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-base-0.1.0-75-aarch64.pkg.tar.zst";
    hash = "sha256-1KXV3ydE2wzaopeFrJOfMlDfhwFT5VD7iFQhrDx7/bU=";
  };
  runtimeArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-runtime-0.1.0-75-aarch64.pkg.tar.zst";
    hash = "sha256-PqR+Iy6qHGsyhWZHBsugGpxdlMHuohQhjCPPnMLK3Fg=";
  };
  imageArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-image-0.1.0-75-aarch64.pkg.tar.zst";
    hash = "sha256-LItERCsM7QF6qxjhhYBmtBxPCtx5BOFZIzNSyHcwW54=";
  };
  guiArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-gui-0.1.0-75-aarch64.pkg.tar.zst";
    hash = "sha256-FNyvGFeZ1VhBvy8nu6OkVU9UM8bQCdd4sK++HhFA4Sc=";
  };

  # AArch64 service add-ons from the same release; GApps and microG are
  # mutually exclusive and selected by programs.droidloom.
  gappsArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-gapps-4.9.20260513-75-aarch64.pkg.tar.zst";
    hash = "sha256-BoRHtZwAYCQe/WUrp881z4hGc0sTXjg5mVhJzR94JHI=";
  };
  microgArchive = pkgs.fetchurl {
    url = "https://github.com/denialwm/droidloom/releases/download/packages/droidloom-microg-0.3.19.252432-75-aarch64.pkg.tar.zst";
    hash = "sha256-Z9sM9nK4MoAecqet39N/hhswDkQNpGRmYwTKiuwzkjc=";
  };
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "droidloom";
  version = "0.1.0-75";
  dontUnpack = true;
  dontStrip = true;
  dontPatchELF = true;
  dontPatchShebangs = true;
  dontAutoPatchelf = true;

  # Upstream currently publishes the NixOS flake only for x86_64, while the
  # Arch Linux ARM packages are available for aarch64. Repackage that set for
  # NixOS. base/runtime/image/gui and the add-ons are 75 for aarch64.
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
    for archive in ${baseArchive} ${runtimeArchive} ${imageArchive} ${guiArchive} ${lib.optionalString gapps "${gappsArchive}"} ${lib.optionalString microg "${microgArchive}"}; do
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
