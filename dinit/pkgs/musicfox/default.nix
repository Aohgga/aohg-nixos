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
  version = "5.4.0";

  src = fetchFromGitHub {
    owner = "go-musicfox";
    repo = "go-musicfox";
    rev = "v${finalAttrs.version}";
    hash = "sha256-LF2una3p/cxcB+hQ99uKY/km6HUyWP9pk1gFZR/8l3k=";
  };

  deleteVendor = true;

  # 构建沙箱不走代理，proxy.golang.org 直连 IPv6 会超时。
  env.GOPROXY = "https://goproxy.cn,direct";

  vendorHash = "sha256-2rXjhMROXX3HqOvrCZqzSBj+tvBs5Wg+ZLijhoTmloc=";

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
