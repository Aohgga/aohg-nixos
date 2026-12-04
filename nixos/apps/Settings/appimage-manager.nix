# AppImage 支持：应用直接运行（不依赖 appimage-run），.AppImage 文件关联到管理器。
# 包本身来自独立仓库（.tack/pins.toml 的 appimage-manager 输入）。
{ inputs, pkgs, ... }:
{
  imports = [ inputs.appimage-manager.nixosModules.default ];

  programs.appimage-manager = {
    enable = true;
    # 补 AppImage 缺少的宿主库：库目录经 AIM_EXTRA_LIBS 进沙箱，包本身进系统 profile。
    extraPackages = [ pkgs.libepoxy ];
  };

  aohg.persistence.home.directories = [
    ".cache/appimage-run"
    ".config/appimage-manager"
  ];
}
