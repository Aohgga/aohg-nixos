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
    tb321fu-noctalia-greeter = prev.callPackage ./tb321fu/noctalia-greeter {
      noctalia-greeter = prev.noctalia-greeter;
    };
    tb321fu-default-cursor = final.callPackage ./tb321fu/default-cursor { };
    tb321fu-udev-hide-vendor-partitions = final.callPackage ./tb321fu/udev-hide-vendor-partitions { };
    denial = final.callPackage ./tb321fu/denial { pkgs = final; };
    droidloom = final.callPackage ./tb321fu/droidloom { pkgs = final; };
    bolttorrent = final.callPackage ./bolttorrent { };
    denial-apps = final.callPackage ./tb321fu/denial-apps-package { pkgs = final; };
    braun = final.callPackage ./tb321fu/denial-apps-package/braun { pkgs = final; };
    steinerd-bridge = import ./tb321fu/denial-apps-package/steinerd-bridge { pkgs = final; };
    tb321fu-steam = final.callPackage ./tb321fu/tb321fu-steam-package { };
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
  dsh = final.callPackage ./dsh { };
  dsh-tui = final.callPackage ./dsh-tui { pkgs = final; };
  elyterminal = final.callPackage ./elyterminal { rustPlatform = elyRustPlatform; };
  elyoffice = final.callPackage ./elyoffice { };
  glide-browser = final.wrapFirefox (final.callPackage ./glide { }) {
    pname = "glide-browser";
  };
  go-musicfox = final.callPackage ./musicfox { };
  helium = final.callPackage ./helium { };
  kitty-wrapper = final.callPackage ./kitty-wrapper { pkgs = final; };
  miku-cursors = final.callPackage ./miku-cursors { };
  mouselook = final.callPackage ./mouselook { };
  opencode-i18n-v2 = final.callPackage ./opencode-i18n-v2 { };
  reims-vgpu = final.callPackage ./reims-vgpu { };
  unifontexmono = final.callPackage ./unifontexmono { };
  wqy-bitmap-song = final.callPackage ./wqy-bitmap-song { };
  zen-browser = final.callPackage ./zen { };
}
// aarch64
