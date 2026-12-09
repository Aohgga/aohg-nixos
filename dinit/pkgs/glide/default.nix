# Glide 的 Linux x86_64 二进制包。
{
  lib,
  stdenv,
  fetchurl,
  config,
  wrapGAppsHook3,
  autoPatchelfHook,
  alsa-lib,
  curl,
  dbus-glib,
  ffmpeg_9,
  gtk3,
  libxtst,
  libva,
  pciutils,
  pipewire,
  adwaita-icon-theme,
  writeText,
  patchelfUnstable,
}:

let
  binaryName = "glide";

  glidePolicies = config.glide-browser.policies or { };

  policiesJson = writeText "glide-browser-policies.json" (
    builtins.toJSON { policies = glidePolicies; }
  );

  pname = "glide-browser-bin-unwrapped";

  version = "0.1.67a";
in

stdenv.mkDerivation {
  inherit pname version;

  src = fetchurl {
    url = "https://github.com/glide-browser/glide/releases/download/${version}/glide.linux-x86_64.tar.xz";
    sha256 = "sha256-G/VXOBdsNWYObia6omRDfufkaz9zk/ygTkv2MLsgPZA=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    patchelfUnstable
    wrapGAppsHook3
  ];

  buildInputs = [
    adwaita-icon-theme
    alsa-lib
    dbus-glib
    gtk3
    libxtst
  ];

  runtimeDependencies = [
    curl
    libva.out
    pciutils
  ];

  appendRunpaths = [ "${pipewire}/lib" ];

  # Firefox uses "relrhack" to manually process relocations from a fixed offset
  patchelfFlags = [ "--no-clobber-old-sections" ];

  installPhase = ''
    runHook preInstall

    mkdir -p $prefix/lib $out/bin
    cp -r . $prefix/lib/glide-browser-bin-${version}

    ln -s $prefix/lib/glide-browser-bin-${version}/glide $out/bin/${binaryName}

    # See: https://github.com/mozilla/policy-templates/blob/master/README.md
    mkdir -p $out/lib/glide-browser-bin-${version}/distribution/
    ln -s ${policiesJson} $out/lib/glide-browser-bin-${version}/distribution/policies.json

    runHook postInstall
  '';

  passthru = {
    applicationName = "Glide";
    inherit binaryName;
    libName = "glide-browser-bin-${version}";
    ffmpegPackage = ffmpeg_9;
    withFFmpeg = true;
    withGSSAPI = true;
    inherit gtk3;
  };

  meta = {
    changelog = "https://glide-browser.app/changelog#${version}";
    description = "Extensible and keyboard-focused web browser, based on Firefox (binary package)";
    homepage = "https://glide-browser.app/";
    license = lib.licenses.mpl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = binaryName;
  };
}
