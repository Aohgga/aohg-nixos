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
        pkgs.mpvScripts.modernz
      ];
    })
    pkgs.mpv-handler
    pkgs.yt-dlp
  ];
  aohg.home =
    let
      user = config.aohg.home.primaryUser;
    in
    {
      xdg.config.files = {
        # osc_color 是 OSC 背景（模糊+描边形成的渐变）和提示框的底色，固定黑色，
        # 不跟主题色走；进度条/高亮/章节点仍用主题的 primary。
        # ModernZ 的设置由 noctalia 模板渲染，配色跟随当前壁纸主题；渲染结果写到
        # ~/.config/mpv/script-opts/modernz.conf（见下面的 [theme.templates.user.modernz]）。
        "noctalia/templates/modernz/modernz.conf".text = ''
          language=zh
          layout=mini
          font=Inter

          osc_color=#000000
          window_title_color={{ colors.on_surface.default.hex }}
          window_controls_color={{ colors.on_surface.default.hex }}
          title_color={{ colors.on_surface.default.hex }}
          cache_info_color={{ colors.on_surface_variant.default.hex }}
          seekbar_cache_color={{ colors.on_surface_variant.default.hex }}
          seekbarfg_color={{ colors.primary.default.hex }}
          seekbarbg_color={{ colors.surface_container.default.hex }}
          seek_handle_color={{ colors.primary.default.hex }}
          seek_handle_border_color={{ colors.background.default.hex }}
          time_color={{ colors.on_surface.default.hex }}
          chapter_title_color={{ colors.on_surface.default.hex }}
          side_buttons_color={{ colors.on_surface.default.hex }}
          middle_buttons_color={{ colors.on_surface.default.hex }}
          playpause_color={{ colors.on_surface.default.hex }}
          held_element_color={{ colors.on_surface_variant.default.hex }}
          hover_effect_color={{ colors.primary.default.hex }}
          thumbnail_box_color={{ colors.background.default.hex }}
          thumbnail_box_outline={{ colors.outline_variant.default.hex }}
          nibble_color={{ colors.primary.default.hex }}
          nibble_current_color={{ colors.on_surface.default.hex }}
          ab_loop_color={{ colors.tertiary.default.hex }}
        '';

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

        # ModernZ 的官方中文语言包（extras/locale 里的 zh 部分）。
        "mpv/script-opts/modernz-locale.json".text = ''
          {
            "zh": {
              "idle": "将文件或 URL 拖放到此处播放",
              "na": "不可用",
              "unknown": "未知",
              "video": "视频",
              "audio": "音频",
              "subtitle": "字幕",
              "no_subs": "无字幕",
              "no_audio": "无音轨",
              "volume": "音量",
              "muted": "静音",
              "playlist": "播放列表",
              "no_playlist": "播放列表为空",
              "chapter": "章节",
              "fullscreen": "全屏",
              "fullscreen_exit": "退出全屏",
              "ontop": "窗口置顶",
              "ontop_disable": "取消窗口置顶",
              "file_loop_enable": "文件循环开启",
              "file_loop_disable": "文件循环关闭",
              "playlist_loop_enable": "播放列表循环开启",
              "playlist_loop_disable": "播放列表循环关闭",
              "shuffle": "随机播放开启",
              "unshuffle": "随机播放关闭",
              "speed_control": "播放速度",
              "screenshot": "截图",
              "stats_info": "统计信息",
              "cache": "缓存",
              "buffering": "缓冲中",
              "zoom_in": "放大",
              "zoom_out": "缩小",
              "download": "下载",
              "download_in_progress": "下载中",
              "downloading": "正在下载",
              "downloaded": "已下载",
              "menu": "菜单"
            }
          }
        '';

        "noctalia/config.toml".text = lib.mkAfter ''
          [theme.templates.user.modernz]
          input_path  = "$XDG_CONFIG_HOME/noctalia/templates/modernz/modernz.conf"
          output_path = "$XDG_CONFIG_HOME/mpv/script-opts/modernz.conf"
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
