{
  lib,
  pkgs,
  ...
}:
{
  fonts = {
    fontconfig = {
      antialias = true;
      confPackages = [
        (pkgs.writeTextDir "etc/fonts/conf.d/99-legion-bitmap.conf" ''
          <?xml version="1.0"?>
          <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
          <fontconfig>
            <!-- 点阵字体保持 1:1、无抗锯齿、无 subpixel；其余字体用全局抗锯齿和 subpixel -->
            <match target="font">
              <test name="family" compare="contains">
                <string>WenQuanYi Bitmap Song</string>
              </test>
              <edit name="antialias" mode="assign">
                <bool>false</bool>
              </edit>
              <edit name="rgba" mode="assign">
                <const>none</const>
              </edit>
              <edit name="hinting" mode="assign">
                <bool>true</bool>
              </edit>
              <edit name="embeddedbitmap" mode="assign">
                <bool>true</bool>
              </edit>
            </match>
            <match target="font">
              <test name="family" qual="any">
                <string>UnifontExMono</string>
              </test>
              <edit name="antialias" mode="assign">
                <bool>false</bool>
              </edit>
              <edit name="rgba" mode="assign">
                <const>none</const>
              </edit>
              <edit name="hinting" mode="assign">
                <bool>true</bool>
              </edit>
            </match>
            <match target="font">
              <test name="family" qual="any">
                <string>Unifont</string>
              </test>
              <edit name="antialias" mode="assign">
                <bool>false</bool>
              </edit>
              <edit name="rgba" mode="assign">
                <const>none</const>
              </edit>
              <edit name="hinting" mode="assign">
                <bool>true</bool>
              </edit>
            </match>
            <!-- Chromium/CEF 的 Skia 拒绝 bitmap-only 字体（helium 在 Mech） -->
            <match target="pattern">
              <test name="prgname" qual="any">
                <string>steamwebhelper</string>
              </test>
              <edit name="family" mode="assign_replace" binding="strong">
                <string>Noto Sans CJK SC</string>
              </edit>
            </match>
            <!-- 非点阵字体只做后备：点阵压到族列表首位，中英文都先用它 -->
            <match target="pattern">
              <test name="family" qual="any">
                <string>sans</string>
              </test>
              <edit name="family" mode="prepend_first" binding="strong">
                <string>WenQuanYi WenQuanYi Bitmap Song</string>
              </edit>
            </match>
            <!-- 大于 22.5pt（96 DPI 下的 30px）才换轮廓：拉丁用 Inter，中文用苹方 -->
            <match target="pattern">
              <test name="family" compare="contains">
                <string>WenQuanYi WenQuanYi</string>
              </test>
              <test name="size" compare="more">
                <double>22.5</double>
              </test>
              <edit name="family" mode="assign_replace" binding="strong">
                <string>Inter</string>
              </edit>
              <edit name="family" mode="append_last" binding="strong">
                <string>PingFang SC</string>
              </edit>
            </match>
            <!-- 12pt 仍吸附到 16px 点阵，避免在非 96 DPI 下缩放位图 -->
            <match target="pattern">
              <test name="family" compare="eq">
                <string>WenQuanYi WenQuanYi Bitmap Song</string>
              </test>
              <test name="size" compare="more_eq">
                <double>12</double>
              </test>
              <edit name="size" mode="assign">
                <double>12</double>
              </edit>
              <edit name="pixelsize" mode="assign">
                <double>16</double>
              </edit>
            </match>
            <!-- 16–30px 之间不放大位图，直接钉在 16px 点阵上 -->
            <match target="pattern">
              <test name="family" compare="contains">
                <string>WenQuanYi WenQuanYi</string>
              </test>
              <test name="pixelsize" compare="more">
                <double>16</double>
              </test>
              <test name="pixelsize" compare="less_eq">
                <double>30</double>
              </test>
              <edit name="size" mode="assign">
                <double>12</double>
              </edit>
              <edit name="pixelsize" mode="assign">
                <double>16</double>
              </edit>
            </match>
            <!-- 按像素请求时同样处理：超过 30px 走 Inter + 苹方 -->
            <match target="pattern">
              <test name="family" compare="contains">
                <string>WenQuanYi WenQuanYi</string>
              </test>
              <test name="pixelsize" compare="more">
                <double>30</double>
              </test>
              <edit name="family" mode="assign_replace" binding="strong">
                <string>Inter</string>
              </edit>
              <edit name="family" mode="append_last" binding="strong">
                <string>PingFang SC</string>
              </edit>
            </match>
            <!-- libass（mpv/uosc/ModernZ）在 Inter 缺中文时回退到苹方；不能回退到
                 点阵 OTB 版宋体，libass 渲染不了纯点阵字体，中文会变成豆腐块。这条
                 放在最后，避免被上面的 Noto 降级规则改掉族列表。 -->
            <match target="pattern">
              <test name="family" qual="any">
                <string>Inter</string>
              </test>
              <edit name="family" mode="append" binding="weak">
                <string>PingFang SC</string>
              </edit>
            </match>
          </fontconfig>
        '')
      ];
      defaultFonts = {
        emoji = [ "Noto Color Emoji" ];
        monospace = [
          "Terminess Nerd Font"
          "WenQuanYi Bitmap Song 12pt Mono"
          "UnifontExMono"
          "SimSun"
        ];
        sansSerif = [
          "WenQuanYi WenQuanYi Bitmap Song"
          "Inter"
          "PingFang SC"
          "Noto Sans CJK SC"
        ];
        serif = [
          "WenQuanYi WenQuanYi Bitmap Song"
          "PingFang SC"
          "Noto Serif CJK SC"
        ];
      };
      hinting = {
        enable = lib.mkForce true;
        style = "full";
      };
    };
  };

  # GTK 的界面设置跟随 Legion 的点阵字体（系统级 settings.ini 覆盖）。
  # Qt 走 qtengine，Legion 与 GTK/kitty 一样用点阵宋体和 Terminess 12。
  programs.qtengine.config.theme = {
    font = lib.mkForce {
      family = "WenQuanYi WenQuanYi Bitmap Song";
      size = 12;
      weight = -1;
    };
    fontFixed = lib.mkForce {
      family = "Terminess Nerd Font";
      size = 12;
      weight = -1;
    };
  };

  environment.etc = {
    "xdg/gtk-3.0/settings.ini".text = lib.mkForce ''
      [Settings]
      gtk-theme-name=adw-gtk3
      gtk-icon-theme-name=Yaru-dark
      gtk-cursor-theme-name=Bibata-Modern-Ice
      gtk-cursor-theme-size=24
      gtk-font-name=WenQuanYi WenQuanYi Bitmap Song 12
    '';

    "xdg/gtk-4.0/settings.ini".text = lib.mkForce ''
      [Settings]
      gtk-theme-name=adw-gtk3
      gtk-icon-theme-name=Yaru-dark
      gtk-cursor-theme-name=Bibata-Modern-Ice
      gtk-cursor-theme-size=24
      gtk-font-name=WenQuanYi WenQuanYi Bitmap Song 12
    '';
  };

  # GTK_USE_PORTAL=1 下 font-name/cursor-size 也走 dconf。
  programs.dconf.profiles.user.databases = lib.mkBefore [
    {
      settings = {
        "org/gnome/desktop/interface" = {
          font-name = "WenQuanYi WenQuanYi Bitmap Song 12";
          cursor-size = lib.gvariant.mkInt32 24;
        };
      };
    }
  ];
}
