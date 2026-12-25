{
  lib,
  stdenv,
  fetchFromGitHub,
  glib,
  cmake,
  libxml2,
  meson,
  ninja,
  pkg-config,
  libgudev,
  systemdLibs,
  polkit,
  udevCheckHook,
  libssc,
}:

stdenv.mkDerivation rec {
  pname = "iio-sensor-proxy";
  version = "3.9";

  src = fetchFromGitHub {
    owner = "GUF296";
    repo = "iio-sensor-proxy";
    rev = "4054d61222b473c1b172a04faf0677845201ec7f";
    hash = "sha256-/fj9cft6sdV1VI9RY4gobbBIoTkXrAwizwgxlzV/iM8=";
  };

  postPatch = ''
    substituteInPlace data/meson.build \
      --replace 'polkit_policy_directory' "'$out/share/polkit-1/actions'"
  '';

  buildInputs = [
    libgudev
    systemdLibs
    polkit
    libssc
  ];

  nativeBuildInputs = [
    meson
    cmake
    glib
    libxml2
    ninja
    pkg-config
    udevCheckHook
  ];

  mesonFlags = [
    (lib.mesonOption "udevrulesdir" "${placeholder "out"}/lib/udev/rules.d")
    (lib.mesonOption "systemdsystemunitdir" "${placeholder "out"}/lib/systemd/system")
    (lib.mesonOption "ssc-support" "enabled")
  ];

  doInstallCheck = true;

  postInstall = ''
    mkdir -p $out/share/dbus-1/system-services
    cat > $out/share/dbus-1/system-services/net.hadess.SensorProxy.service <<EOF
[D-BUS Service]
Name=net.hadess.SensorProxy
Exec=$out/libexec/iio-sensor-proxy
User=root
SystemdService=iio-sensor-proxy.service
EOF
  '';

  meta = {
    description = "Proxy for sending IIO sensor data to D-Bus";
    homepage = "https://github.com/GUF296/iio-sensor-proxy";
    license = lib.licenses.gpl3Only;
    mainProgram = "monitor-sensor";
    platforms = lib.platforms.linux;
  };
}
