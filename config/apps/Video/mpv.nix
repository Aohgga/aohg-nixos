# 用户模块：mpv 及其 handler，配置写在 ~/.config/mpv。
{
  lib,
  config,
  pkgs,
  ...
}:
{
  environment.systemPackages = [
    (pkgs.mpv.override {
      scripts = [
        pkgs.bilibili-mpv
        pkgs.mpvScripts.material-osc
        pkgs.mpvScripts.thumbfast
      ];
    })
    pkgs.mpv-handler
    pkgs.yt-dlp
  ];
  aohg.home = {
    xdg.config.files = {
      "mpv-handler/config.toml".source = (pkgs.formats.toml { }).generate "mpv-handler.toml" (
        {
          mpv = "/run/current-system/sw/bin/mpv";
          ytdl = "${pkgs.yt-dlp}/bin/yt-dlp";
        }
        // lib.optionalAttrs (config.networking.proxy.default != null) {
          proxy = config.networking.proxy.default;
        }
      );

      "mpv/mpv.conf".text = ''
        vo=gpu-next
        hwdec=vulkan
        gpu-api=vulkan
        gpu-context=waylandvk
        # umbriel 的 wp_color_manager_v1 对重复创建的 surface 会断开客户端，
        # 默认 auto 会在 Wayland 上启用色彩管理，播放时被踢出。
        target-colorspace-hint=no
        profile=gpu-hq
        # 逐行片源不需要反交错；hwdec=vulkan 下 mpv 会尝试 bwdif_vulkan，而
        # 这个 ffmpeg 构建没有该滤镜（会报 "filter 'bwdif_vulkan' not found"
        # 并回退成 HW download）。真正看隔行片源时再删掉这行。
        deinterlace=no
        sub-auto=fuzzy
        osd-bar=no
        osd-font=Inter
        osc=no
        save-position-on-quit=yes
      '';
    };

    # 文件管理器（luciole/yazi 经 xdg-open）会读 mpv.desktop 的
    # --player-operation-mode=pseudo-gui（即 --idle），播放完不退出；
    # 覆盖成普通模式，让播放结束即关闭。
    xdg.data.files."applications/mpv.desktop".text =
      lib.replaceStrings [ "Exec=mpv --player-operation-mode=pseudo-gui -- %U" ] [ "Exec=mpv -- %U" ]
        (builtins.readFile "${pkgs.mpv}/share/applications/mpv.desktop");
  };
  aohg.persistence.home.directories = [
    ".config/mpv"
    ".config/mpv-handler"
    ".local/state/mpv"
  ];
}
