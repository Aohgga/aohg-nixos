{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  json_c,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "hexagonrpc";
  version = "0.4.0-tb321fu";

  src = fetchFromGitHub {
    owner = "GUF296";
    repo = "hexagonrpc";
    rev = "86d7a139ef35bb2e62ea13bd7b166a1ec08a4b97";
    hash = "sha256-eoD9TVBBkfU7F3GAQmcVXcQofHsJKc96n5oatl9K/SI=";
  };

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
  ];

  buildInputs = [ json_c ];

  postPatch = ''
    substituteInPlace hexagonrpcd/apps_std.c \
      --replace-fail 'Y700_REGISTRY_ROOT' 'QCOM_SNS_REGISTRY_ROOT' \
      --replace-fail '/var/lib/y700-sns/persist/sensors/registry' '/var/lib/qcom-sns/persist/sensors/registry'
  '';

  strictDeps = true;

  meta = {
    description = "Userspace daemon for talking to Qualcomm DSPs";
    homepage = "https://github.com/GUF296/hexagonrpc";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.linux;
  };
})
