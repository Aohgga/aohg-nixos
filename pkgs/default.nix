# 本地维护的包，由 dinit 树的 nixpkgs overlay 应用。
final: prev:
let
  # ELY 应用需要 Rust 1.100；当前固定的 nixpkgs 还是 1.99.1。这里只从
  # staging 快照借 Rust 工具链，其余构建依赖仍用本仓库的 nixpkgs。
  elyRustPlatform =
    if prev.stdenv.hostPlatform.isAarch64 then
      prev.makeRustPlatform {
        rustc =
          (import (builtins.fetchTarball {
            url = "https://github.com/NixOS/nixpkgs/archive/86bd46593cb6fe02e095cf4b71e96dfc60bf07fd.tar.gz";
            sha256 = "sha256-lT3aJIG0ht0lFzi0nvXENqSQ/2DzS2qrFES8qx3R/NI=";
          }) {
            system = prev.stdenv.hostPlatform.system;
            config.allowUnfree = true;
          }).rustc;
        cargo =
          (import (builtins.fetchTarball {
            url = "https://github.com/NixOS/nixpkgs/archive/86bd46593cb6fe02e095cf4b71e96dfc60bf07fd.tar.gz";
            sha256 = "sha256-lT3aJIG0ht0lFzi0nvXENqSQ/2DzS2qrFES8qx3R/NI=";
          }) {
            system = prev.stdenv.hostPlatform.system;
            config.allowUnfree = true;
          }).cargo;
      }
    else
      prev.rustPlatform;

  aarch64 = prev.lib.optionalAttrs prev.stdenv.hostPlatform.isAarch64 {
    tb321fu-umbriel = prev.umbriel.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ./tb321fu/umbriel/0001-touch-remap-before-first-event.patch
        ./tb321fu/umbriel/0002-output-description-fallback.patch
      ];
      doCheck = false;
    });
    # Noctalia 的 accent-color 需要 Settings portal；版本随 nixpkgs pin 固定为 1.1.0，
    # 补丁按该版本维护。
    tb321fu-xdg-desktop-portal-umbriel = prev.xdg-desktop-portal-umbriel.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ./tb321fu/xdg-desktop-portal-umbriel/0001-settings-portal.patch
      ];
    });
    tb321fu-noctalia-greeter = prev.callPackage ./tb321fu/noctalia-greeter {
      noctalia-greeter = prev.noctalia-greeter;
    };
    tb321fu-keypad = final.callPackage ./tb321fu/keypad { };
    # LocalSend 的 aarch64 Flutter engine 不带 Fontconfig，注入包内 CJK 字体。
    localsend = final.callPackage ./tb321fu/localsend { inherit (prev) localsend; };
    tb321fu-default-cursor = final.callPackage ./tb321fu/default-cursor { };
    tb321fu-udev-hide-vendor-partitions = final.callPackage ./tb321fu/udev-hide-vendor-partitions { };
    denial = final.callPackage ./tb321fu/denial { pkgs = final; };
    droidloom = final.callPackage ./tb321fu/droidloom { pkgs = final; };
    tb321fu-steam = final.callPackage ./tb321fu/tb321fu-steam-package { };
    # 在 Nixpkgs libcamera 0.8.0 上保留 GUF296 的 Y700 传感器、AF、闪光支持，IPA 使用 0.8.0 通用算法。
    # 只给 TB321FU 的 PipeWire 服务使用，避免覆盖全局 libcamera/pipewire 引起连锁重编。
    tb321fu-libcamera = prev.libcamera.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ./tb321fu/camera/0001-y700-camera-stack.patch
        ./tb321fu/camera/0002-increase-af-stats-rate.patch
      ];
    });
    tb321fu-pipewire = (prev.pipewire.override { libcamera = final.tb321fu-libcamera; }).overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ./tb321fu/camera/0003-pipewire-auto-af-trigger.patch
      ];
    });
    tb321fu-wireplumber = (prev.wireplumber.override {
      pipewire = final.tb321fu-pipewire;
      enableDocs = false;
    }).overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ./tb321fu/camera/0004-wireplumber-y700-camera-label.patch
      ];
    });
    qcom-sns-libssc = final.callPackage ./tb321fu/sensors/libssc.nix { };
    qcom-sns-hexagonrpc = final.callPackage ./tb321fu/sensors/hexagonrpc.nix { };
    qcom-sns-iio-sensor-proxy = final.callPackage ./tb321fu/sensors/iio-sensor-proxy.nix {
      libssc = final.qcom-sns-libssc;
    };
    tb321fu-sensor-data = final.callPackage ./tb321fu/sensors/sensor-data.nix { };
    tb321fu-sns-init = final.callPackage ./tb321fu/sensors/sns-init.nix {
      hexagonrpc = final.qcom-sns-hexagonrpc;
      sensorData = final.tb321fu-sensor-data;
    };
    tb321fu-haptics = final.callPackage ./tb321fu/haptics { };
  };
in
{
  # Legion 使用的 swayimg 点阵字体补丁版本。
  swayimg-legion = prev.swayimg.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ../resources/patches/swayimg/mono-bitmap.patch
    ];
  });

  bilibili-mpv = final.callPackage ./bilibili-mpv { };
  agenix =
    final.callPackage
      (import (
        final.fetchFromGitHub {
          owner = "ryantm";
          repo = "agenix";
          rev = "60b6a60f2503f93d131b74c2f7f8600dc6ffbb28";
          hash = "sha256-yPlK2RCDORlzdflKxIudPZ1fspEGTvHxrdUl54R1mOk=";
        }
        + "/pkgs/agenix.nix"
      ))
      {
        runShellcheck = false;
      };
  bookokrat = final.callPackage ./bookokrat { };
  bolttorrent = final.callPackage ./bolttorrent { };
  dsh = final.callPackage ./dsh { };
  dsh-web = final.callPackage ./dsh-web { };
  dsh-tui = final.callPackage ./dsh-tui { pkgs = final; };
  elyterminal = final.callPackage ./elyterminal { rustPlatform = elyRustPlatform; };
  elyoffice = final.callPackage ./elyoffice { };
  glide-browser = final.wrapFirefox (final.callPackage ./glide { }) {
    pname = "glide-browser";
  };
  go-musicfox = final.callPackage ./musicfox { };
  helium = final.callPackage ./helium { };
  kitty-wrapper = final.callPackage ./kitty-wrapper { pkgs = final; };
  material-osc = final.mpvScripts.material-osc;
  miku-cursors = final.callPackage ./miku-cursors { };
  mpvScripts = prev.mpvScripts.overrideScope (scriptSelf: _scriptSuper: {
    material-osc = scriptSelf.callPackage ./material-osc { };
  });
  mouselook = final.callPackage ./mouselook { };
  opencode-i18n-v2 = final.callPackage ./opencode-i18n-v2 { };
  reims-vgpu = final.callPackage ./reims-vgpu { };
  unifontexmono = final.callPackage ./unifontexmono { };
  wqy-bitmap-song = final.callPackage ./wqy-bitmap-song { };
  yaru-icons = prev.yaru-theme.overrideAttrs (_: {
    pname = "yaru-icons";
    version = "27.04.0";

    src = prev.fetchFromGitHub {
      owner = "ubuntu";
      repo = "yaru";
      tag = "27.04.0";
      hash = "sha256-BmTMdI+ejLbHM600ydnOzsty7dINs0Qhpsr+VgqG0No=";
    };

    # 不再继承 humanity。
    propagatedBuildInputs = [ prev.hicolor-icon-theme ];

    postPatch = ''
      patchShebangs .
      # 精简后没有 GNOME Shell 的 schema 目录。
      substituteInPlace meson.build \
        --replace-fail 'gnome.post_install(glib_compile_schemas: true)' \
        'gnome.post_install(glib_compile_schemas: false)'
    '';

    mesonFlags = [
      "-Dicons=true"
      # 图标组件需要 GTK 组件生成强调色定义；GTK 主题本身在安装后删除。
      "-Dgtk=true"
      "-Dmetacity=false"
      "-Dgnome-shell=false"
      "-Dgtksourceview=false"
      "-Dsounds=false"
      "-Dsessions=false"
      "-Dcinnamon-shell=false"
      "-Dubuntu-unity=false"
      "-Dxfwm4=false"
      "-Dcinnamon=false"
      "-Dcinnamon-dark=false"
      "-Dmate=false"
      "-Dmate-dark=false"
      "-Ddefault=true"
      "-Ddark=true"
      # 动态配色由 Noctalia 处理，不需要固定的强调色变体。
      "-Daccent-colors="
    ];

    postInstall = ''
      # 只留下 share/icons；其余组件输出（GTK 主题等）全部移除。
      find "$out/share" -mindepth 1 -maxdepth 1 ! -name icons -exec rm -rf {} +
      rm -rf "$out/bin" "$out/lib" "$out/libexec" "$out/etc" "$out/var"
    '';
  });
  zen-browser = final.callPackage ./zen { };
}
// aarch64
