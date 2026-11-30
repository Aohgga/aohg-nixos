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

  # sandbox 挂载需要 setuid 的 fusermount3，由 wrapper 提供
  programs.fuse.enable = true;
}
