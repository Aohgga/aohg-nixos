# AppImage 支持：本模块默认开启 programs.appimage（binfmt + appimage-run），
# 并把 .AppImage 文件关联到 AppImage 管理器。
# 包本身来自独立仓库（.tack/pins.toml 的 appimage-manager 输入）。
{ inputs, pkgs, ... }:
{
  imports = [ inputs.appimage-manager.nixosModules.default ];

  programs.appimage-manager = {
    enable = true;
    # 部分 AppImage 需要 libepoxy（原来手写 appimage-run.override 的那项）。
    appimageRun.extraPackages = [ pkgs.libepoxy ];
  };
}
