# 两个主机共用的启动画面。
#
# 主题与 UKI 的 `.splash` 帧一致：黑色背景，中间是 220px
# 的 NixOS 雪花，没有固件 logo，也没有底部水印，因此
# stub -> plymouth 的交接是无缝的。上游的 spinner 旋转图标
# 保留在雪花下方，作为唯一的“系统仍在运行”提示，并在 plymouth 退出、
# 把显示交给 greetd 时消失（UseEndAnimation=false）。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # 与 UKI `.splash` 配套的启动画面素材（profiles/system.nix）：
  # sd-stub 把屏幕填黑，并将主机原生分辨率的 BMP 居中放置而不缩放
  # （Legion 1920x1080，Mech 2560x1440），因此可见帧就是“黑色背景 +
  # 中间的 220px NixOS 雪花”。下面的主题精确复现这一点（没有 BGRT 固件 logo，
  # 没有底部水印），使 stub -> plymouth 的交接无缝；
  # 上游 spinner 旋转图标保留在雪花下方，作为唯一的
  # “系统仍在运行”提示，并在 plymouth 退出、
  # 把显示交给 greetd 时淡出（而不是卡住）。
  plymouthTheme =
    pkgs.runCommand "legion-plymouth-theme" { nativeBuildInputs = [ pkgs.imagemagick ]; }
      ''
            theme=$out/share/plymouth/themes/legion
            spinner=${config.boot.plymouth.package}/share/plymouth/themes/spinner
            mkdir -p $theme
            # throbber-*.png / progress-*.png / 对话框素材来自上游 spinner；
            # 上游的结束动画在下面重新生成。
            cp $spinner/*.png $theme/
            rm -f $theme/watermark.png $theme/animation-*.png
            convert ${pkgs.nixos-icons}/share/icons/hicolor/1024x1024/apps/nix-snowflake-white.png \
              -resize 220x220 $theme/watermark.png
            # 结束动画帧。目前使用 `[boot-up] UseEndAnimation=false`：
            # 淡出路径（throbber 停止触发器 + 逐视图动画）有时会
            # 让 throbber 冻结，或使退出过程卡住。简单路径会停止
            # throbber 并重绘其区域，因此 spinner 立即消失，
            # 保留下来的帧只有背景 + 雪花。这些帧仍保留
            # 在主题中（上游 spinner 的淡出，最后一帧透明），
            # 以便通过翻转该开关重新启用淡出。
            i=0
            for f in $spinner/animation-*.png; do
              i=$((i + 1))
              [ $((i % 3)) -eq 1 ] || continue
              cp "$f" "$theme/startup-animation-$(printf '%04d' $i).png"
            done
            for n in 1 2 3; do
              cp $spinner/animation-0036.png "$theme/startup-animation-$(printf '%04d' $((100 + n))).png"
            done
            # 上游 spinner PNG 带重复 eXIf 块，Plymouth/libpng 会刷大量警告；
            # 所有 PNG 都生成完之后统一去掉元数据。
            for f in "$theme"/*.png; do
              convert "$f" -strip "$f.tmp"
              mv "$f.tmp" "$f"
            done
            cat > $theme/legion.plymouth <<EOF
        [Plymouth Theme]
        Name=Legion
        Description=NixOS dinit splash (matches the UKI .splash)
        ModuleName=two-step

        [two-step]
        Font=Cantarell 12
        TitleFont=Cantarell Light 30
        ImageDir=$theme
        WatermarkHorizontalAlignment=.5
        WatermarkVerticalAlignment=.5
        HorizontalAlignment=.5
        VerticalAlignment=.66
        Transition=none
        TransitionDuration=0.0
        BackgroundStartColor=0x000000
        BackgroundEndColor=0x000000
        ProgressBarBackgroundColor=0x303030
        ProgressBarForegroundColor=0xffffff
        MessageBelowAnimation=true

        [boot-up]
        UseEndAnimation=false
        UseFirmwareBackground=false

        # 关机和重启使用相同的素材和相同的 spinner。这里同样保持
        # 结束动画关闭：spinner 必须存活到 dinit 执行
        # 关机系统调用（结束动画需要 shutdown-animation-* 帧，
        # 并且会在机器真正关机之前就停止 spinner）。
        [shutdown]
        UseEndAnimation=false
        UseFirmwareBackground=false

        [reboot]
        UseEndAnimation=false
        UseFirmwareBackground=false
        EOF
      '';
in
{
  boot.plymouth = {
    themePackages = [ plymouthTheme ];
    theme = "legion";
  };

  # 在 stage 2 启动 plymouthd，而不是在 initrd 中。脚本化 initrd
  # 没有 udev，因此 stage-1 的 plymouth 只能在 simpledrm 上运行
  #（当 i915 接管设备时就会卡住），或者在未初始化的 i915 设备上运行
  #（plymouth/libudev 会跳过没有 /run/udev/data 条目的设备，这会使
  # 启动画面空白）。在 stage 2 中，dinit 的 `plymouth-start` 服务等待
  # udev 初始化 i915 显卡，然后在上面绘制；在此之前由 UKI 的 .splash
  # 帧填补时间，而 `plymouth-quit` 仍会在 greetd 之前用
  # --retain-splash 释放 DRM 设备。
  # 默认在 stage 2 启动 plymouthd；需要从 initrd 启动的主机可覆盖为 true。
  dinit.initrd.plymouth = lib.mkDefault false;
}
