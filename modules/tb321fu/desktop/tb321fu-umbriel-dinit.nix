# TB321FU 的 UMBRIEL/Noctalia（dinit）。
#
# 用户配置由 aohg.home 部署；这里只接线合成器、shell、portal 和输入辅助程序。
{
  pkgs,
  ...
}:
{
  # Noctalia 的加密剪贴板历史需要 Secret Service；PAM 同时在登录时解锁 keyring。
  aohg.security.gnome-keyring.enable = true;

  environment.systemPackages = [
    pkgs.wireplumber
  ];

  # Xwayland（Denial 会话启动时使用）需要这两个目录；dinit 的 tmpfiles
  # 没有替 X11 建它们，/tmp 又是 tmpfs，重启后必须重新创建。
  dinit.tmpfiles.rules = [
    "d /tmp/.X11-unix 1777 root root -"
    "d /tmp/.ICE-unix 1777 root root -"
  ];
}
