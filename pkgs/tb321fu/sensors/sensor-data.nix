{ lib, stdenvNoCC, fetchFromGitHub }:

stdenvNoCC.mkDerivation {
  pname = "tb321fu-sensor-data";
  version = "20260627.1";

  src = fetchFromGitHub {
    owner = "GUF296";
    repo = "tb321fu-sensor-debs";
    rev = "6e8d99cef4b42c5567dbdf88d712dc45fa23d887";
    hash = "sha256-x58SEpTtufDjxRPEacL8qo2y9qao4UoQttbKTV6QNrU=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -d $out/share/qcom/sm8650/Lenovo/tb321fu
    cp -a device-data/hexagonfs/sensors $out/share/qcom/sm8650/Lenovo/tb321fu/
    cp -a device-data/hexagonfs/socinfo $out/share/qcom/sm8650/Lenovo/tb321fu/

    install -d $out/share/qcom/conf.d
    cat > $out/share/qcom/conf.d/tb321fu.yaml <<'EOF'
machines:
  "Lenovo Legion Y700 (2025) / TB321FU":
    DSP_LIBRARY_PATH: "/sm8650/Lenovo/tb321fu/"
EOF

    install -Dm644 ${./80-tb321fu-qcom-sns.rules} \
      $out/lib/udev/rules.d/80-tb321fu-qcom-sns.rules

    runHook postInstall
  '';

  meta = {
    description = "Sensor registry data for Lenovo Legion Y700 TB321FU";
    homepage = "https://github.com/GUF296/tb321fu-sensor-debs";
    platforms = lib.platforms.linux;
  };
}
