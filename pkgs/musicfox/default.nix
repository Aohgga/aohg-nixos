# go-musicfox 只发源码，按上游 tag 用 buildGoModule 构建。
{
  lib,
  buildGoModule,
  fetchFromGitHub,
  pkg-config,
  flac,
  alsa-lib,
}:

buildGoModule (finalAttrs: {
  pname = "go-musicfox";
  version = "5.2.1";

  src = fetchFromGitHub {
    owner = "go-musicfox";
    repo = "go-musicfox";
    rev = "v${finalAttrs.version}";
    hash = "sha256-YGMHA7IRvReKO8PKlqKsMvWXsjDDq9Ym6WGWiSURORM=";
  };

  deleteVendor = true;

  vendorHash = "sha256-g7CzKiukHY4DrUKDMinpYmuhGE27g5QFVYgvXyaQsQ4=";

  subPackages = [ "cmd/musicfox.go" ];

  ldflags = [
    "-s"
    "-w"
    "-X github.com/go-musicfox/go-musicfox/internal/types.AppVersion=${finalAttrs.version}"
  ];

  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [
    flac
    alsa-lib
  ];

  meta = {
    description = "Terminal netease cloud music client written in Go";
    homepage = "https://github.com/go-musicfox/go-musicfox";
    license = lib.licenses.gpl3Plus;
    mainProgram = "musicfox";
  };
})
