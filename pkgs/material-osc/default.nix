{
  lib,
  buildLua,
  fetchurl,
  unzip,
  curl,
  inotify-tools,
}:

buildLua (finalAttrs: {
  pname = "material-osc";
  version = "0.0.16";

  src = fetchurl {
    url = "https://github.com/brahmkshatriya/material-osc/releases/download/${finalAttrs.version}/material-osc.zip";
    hash = "sha256-C61lPTbRTXm3ujhRl7HIKBN/+KKTevW9FS9XnH3QgzY=";
  };

  nativeBuildInputs = [ unzip ];

  sourceRoot = ".";
  unpackPhase = ''
    runHook preUnpack
    unzip -q "$src"
    runHook postUnpack
  '';

  runtime-dependencies = [
    curl
    inotify-tools
  ];

  scriptPath = "scripts/material-osc.lua";

  postInstall = ''
    mkdir -p "$out/share/mpv/fonts"
    for font in fonts/*; do
      [ -f "$font" ] || continue
      name="$(basename "$font")"
      case "$name" in
        *.otf) subdir="opentype" ;;
        *.ttf) subdir="truetype" ;;
        *) subdir="misc" ;;
      esac
      install -Dm644 "$font" "$out/share/fonts/$subdir/$name"
      ln -s "$out/share/fonts/$subdir/$name" "$out/share/mpv/fonts/$name"
    done
    install -Dm644 material-osc-LICENSE.md "$out/share/licenses/material-osc/LICENSE.md"
  '';

  passthru.fontDirectories = [ "${finalAttrs.finalPackage}/share/fonts" ];

  meta = {
    description = "Quality of life OSC for mpv";
    homepage = "https://github.com/brahmkshatriya/material-osc";
    license = with lib.licenses; [
      gpl3Only # material-osc Lua source
      ofl # Google Sans Flex
      asl20 # Material Symbols Rounded
    ];
    platforms = lib.platforms.all;
  };
})
