{
  lib,
  stdenvNoCC,
  runCommand,
  localsend,
  source-han-sans,
  python3,
  jq,
}:

let
  # LocalSend 的 aarch64 Flutter engine 不带 Fontconfig，无法加载系统
  # Noto Sans CJK；把字体作为 Flutter asset 注入它按语言选择的字体族。
  cjkFont = runCommand "localsend-cjk-font" {
    nativeBuildInputs = [ (python3.withPackages (ps: [ ps.fonttools ])) ];
  } ''
    python3 - ${source-han-sans}/share/fonts/truetype/SourceHanSans.ttc "$out" <<'PY'
    import sys
    from fontTools.ttLib import TTCollection

    src, out = sys.argv[1], sys.argv[2]
    for face in TTCollection(src).fonts:
        name = face["name"]
        if name.getDebugName(1) == "Source Han Sans SC" and name.getDebugName(2) == "Regular":
            face.save(out)
            break
    else:
        sys.exit("Source Han Sans SC Regular face not found")
    PY
  '';
in
stdenvNoCC.mkDerivation {
  pname = "localsend";
  inherit (localsend) version;

  dontUnpack = true;
  dontFixup = true;
  nativeBuildInputs = [ jq ];

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -a ${localsend}/. "$out"/
    chmod -R u+w "$out"

    substituteInPlace "$out/bin/localsend_app" --replace-fail ${localsend} "$out"

    install -Dm644 ${cjkFont} \
      "$out/app/localsend/data/flutter_assets/fonts/SourceHanSansSC-Regular.otf"

    manifest="$out/app/localsend/data/flutter_assets/FontManifest.json"
    jq '. + [
      {"family":"Noto Sans","fonts":[{"asset":"fonts/SourceHanSansSC-Regular.otf"}]},
      {"family":"Noto Sans CJK SC","fonts":[{"asset":"fonts/SourceHanSansSC-Regular.otf"}]},
      {"family":"Noto Sans CJK JP","fonts":[{"asset":"fonts/SourceHanSansSC-Regular.otf"}]},
      {"family":"Noto Sans CJK KR","fonts":[{"asset":"fonts/SourceHanSansSC-Regular.otf"}]},
      {"family":"Noto Sans CJK TC","fonts":[{"asset":"fonts/SourceHanSansSC-Regular.otf"}]}
    ]' "$manifest" > "$manifest.new"
    mv "$manifest.new" "$manifest"
    runHook postInstall
  '';

  meta = localsend.meta;
}
