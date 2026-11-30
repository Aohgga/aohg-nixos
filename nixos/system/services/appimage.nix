{ inputs, pkgs, ... }:
{
  programs.appimage = {
    enable = true;
    package = pkgs.appimage-run.override {
      extraPkgs = pkgs: [
        pkgs.libepoxy
      ];
    };
    binfmt = true;
  };

  environment.systemPackages = [
    inputs.app-manager.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
