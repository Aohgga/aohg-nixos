# AppImage 支持：binfmt（appimage-run）由 programs.appimage 提供，
# AppImage 管理器负责把文件放进 ~/Applications 并注册桌面条目。
{ inputs, pkgs, ... }:
let
  appimage-manager = pkgs.callPackage ../../../pkgs/appimage-manager/nix/package.nix {
    noctaliaSrc = inputs.noctalia;
  };
in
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
    appimage-manager
  ];

  # xdg-open 一个 AppImage 时交给管理器选择安装/替换/共存。
  xdg.mime.defaultApplications = {
    "application/x-iso9660-appimage" = "appimage-manager.desktop";
    "application/vnd.appimage" = "appimage-manager.desktop";
  };
}
