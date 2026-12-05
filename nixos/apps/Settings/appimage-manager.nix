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

  # /home 是易失子卷，appimage-manager 的状态要跟着持久化：
  #   .config/appimage-manager       配置、隔离/沙箱/启动参数覆盖、colors.toml
  #   .local/share/appimage-manager  启动器 + registry.json（0.5.0 起记录安装/校验和）
  #   .local/state/appimage-manager  调试日志
  # `~/Applications`（AppImage 本体和隐藏隔离目录）、`.local/share/applications`、
  # `.local/share/icons`、`.local/bin` 已由 user.nix / theme.nix / environment.nix 持久化。
  aohg.persistence.home.directories = [
    ".cache/appimage-run"
    ".config/appimage-manager"
    ".local/share/appimage-manager"
    ".local/state/appimage-manager"
  ];
}
