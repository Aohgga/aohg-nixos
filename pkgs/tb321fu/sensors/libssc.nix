{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  glib,
  protobuf,
  protobufc,
  libqmi,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "libssc";
  version = "0.4.3-tb321fu";

  src = fetchFromGitHub {
    owner = "GUF296";
    repo = "libssc";
    rev = "b7719402d5d45f64d8ac533ff02698fdd84e1edc";
    hash = "sha256-jEL28MXkLvcwxhN1QULinAMJiYwQm0fs6UPMgOEvmCs=";
  };

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    protobuf
    protobufc
  ];

  buildInputs = [
    glib
    protobufc
  ];

  propagatedBuildInputs = [ libqmi ];

  strictDeps = true;

  meta = {
    description = "Library for exposing Qualcomm Sensor Core sensors to Linux";
    homepage = "https://github.com/GUF296/libssc";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
})
