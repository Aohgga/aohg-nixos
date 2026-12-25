# 自定义原因：BoltTorrent 只发布预编译归档，Nixpkgs 没有该包；这里直接
# 解包 aarch64/x86_64 Linux 归档并修补动态链接。
{
  pkgs,
}:

let
  inherit (pkgs) lib;
  version = "2.8.2";
  sources = {
    aarch64-linux = {
      archive = "arm64";
      url = "https://github.com/Piwqust/BoltTorrent/releases/download/v${version}/bolttorrent-linux-arm64.tar.gz";
      hash = "sha256-c93Rmd0yZ3ponVFhqWp4LCC5PihIlfGklqNCEnkecxY=";
    };
    x86_64-linux = {
      archive = "x86_64";
      url = "https://github.com/Piwqust/BoltTorrent/releases/download/v${version}/bolttorrent-linux-x86_64.tar.gz";
      hash = "sha256-CPMpbmqtqB3sGIbTMvWb5Yfwi0ao0WqATQfDueD1TGo=";
    };
  };
  source =
    sources.${pkgs.stdenv.hostPlatform.system}
      or (throw "bolttorrent: unsupported system ${pkgs.stdenv.hostPlatform.system}");
  # 更新通常在 x86_64 主机上执行，而 pkgs.fetchurl 的派生要求目标平台；
  # 用 builtin:fetchurl 让源码获取与目标系统无关。
  makeSrc =
    {
      url,
      archive,
      outputHash,
    }:
    builtins.derivation {
      name = "bolttorrent-${version}-linux-${archive}.tar.gz";
      builder = "builtin:fetchurl";
      system = "builtin";
      inherit url;
      inherit outputHash;
      outputHashAlgo = "sha256";
      outputHashMode = "flat";
      impureEnvVars = lib.fetchers.proxyImpureEnvVars;
      preferLocalBuild = true;
    };
  src =
    makeSrc {
      inherit (source) url archive;
      outputHash = source.hash;
    }
    // {
      inherit (source) url;
      overrideAttrs =
        f:
        let
          overrides = f {
            inherit (src) outputHash outputHashAlgo outputHashMode;
          };
        in
        makeSrc {
          inherit (source) url archive;
          outputHash = overrides.outputHash;
        };
    };
  # 上游程序在运行时加载这些库。
  runtimeLibraryPath = lib.makeLibraryPath (
    with pkgs;
    [
      fontconfig
      glib
      libglvnd
      libx11
      libxcb
      libxkbcommon
      mesa
      vulkan-loader
      wayland
    ]
  );
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "bolttorrent";
  inherit version;
  inherit src;

  dontStrip = true;

  nativeBuildInputs = with pkgs; [
    autoPatchelfHook
    patchelf
  ];
  buildInputs = with pkgs; [
    libgcc
    libxcb
    libxkbcommon
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r bin lib share $out/
    runHook postInstall
  '';

  # 随包附带 libxkbcommon/libxcb，供程序优先于系统的同类库使用。
  appendRunpaths = [
    "$ORIGIN/../lib/bolttorrent"
    runtimeLibraryPath
  ];

  meta = {
    description = "Fast BitTorrent client with a qBittorrent-compatible Web API";
    homepage = "https://github.com/Piwqust/BoltTorrent";
    license = lib.licenses.gpl3Plus;
    platforms = builtins.attrNames sources;
    mainProgram = "bolttorrent";
  };
}
