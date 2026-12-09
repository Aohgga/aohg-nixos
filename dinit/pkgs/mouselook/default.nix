# 常驻的小步长鼠标注入器：按住方向键时以 600 次/秒注入 1px 位移，
# 比每步 fork 一个 ydotool 顺滑得多，空闲时 poll 阻塞不占 CPU。
{ stdenv }:
stdenv.mkDerivation {
  pname = "mouselook";
  version = "1";
  src = ./mouselook.c;

  dontUnpack = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    $CC -O2 -Wall $src -o $out/bin/mouselook
    runHook postInstall
  '';

  meta.mainProgram = "mouselook";
}
