# bookokrat 上游只发 musl 静态二进制，直接取用，省掉 Rust + mupdf 的构建。
{
  lib,
  stdenvNoCC,
  fetchurl,
}:

stdenvNoCC.mkDerivation rec {
  pname = "bookokrat";
  version = "0.3.14";

  src = fetchurl {
    url = "https://github.com/bugzmanov/bookokrat/releases/download/v${version}/bookokrat-v${version}-x86_64-unknown-linux-musl.tar.gz";
    hash = "sha256-Wx8Y+nVNdfK/tHpag3NNsesH+q8LTxclVZ9nqlkZ2+U=";
  };

  dontBuild = true;
  dontUnpack = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    tar xzf $src -C $out/bin
    chmod +x $out/bin/bookokrat
    runHook postInstall
  '';

  meta = {
    description = "Terminal EPUB/PDF/DJVU book reader with Vim-style keybindings";
    homepage = "https://github.com/bugzmanov/bookokrat";
    license = lib.licenses.agpl3Plus;
    mainProgram = "bookokrat";
    platforms = [ "x86_64-linux" ];
  };
}
