{ appimageManagerPkg, ... }:
{
  environment.systemPackages = [
    appimageManagerPkg
  ];
    aohg.persistence.home.directories = [
      ".cache/appimage-run"
      ".config/appimage-manager"
      ".local/share/appimage-manager"
      ".local/state/appimage-manager"
    ];
}
