{
  lib,
  buildNpmPackage,
  fetchurl,
}:
buildNpmPackage rec {
  pname = "opencode-i18n-v2";
  version = "0.5.1";

  src = fetchurl {
    url = "https://registry.npmjs.org/opencode-i18n-v2/-/opencode-i18n-v2-${version}.tgz";
    hash = "sha256-nXOVVYWfhunXqej2kjJsb4UQca9DB4T9EjcnOeUJ79s=";
  };

  lockFile = ./package-lock.json;

  postPatch = ''
    install -m 0644 ${lockFile} package-lock.json
  '';

  npmDepsHash = "sha256-ECn4FcAREHaL9pSwo2tDrNJdB0xrc9fJbUptqMwpZTg=";
  npmInstallFlags = [ "--ignore-scripts" ];

  dontNpmBuild = true;
  buildPhase = ":";

  meta = {
    description = "OpenCode i18n plugin — Chinese/Traditional Chinese interface localization";
    homepage = "https://www.npmjs.com/package/opencode-i18n-v2";
    license = lib.licenses.mit;
  };
}
