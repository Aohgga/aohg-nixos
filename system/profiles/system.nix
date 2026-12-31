# 构建一个 dinit 系统及其 UKI/启动文件。
#
# 每个主机共用此文件（主机名等从配置里读）：
#   nix-build profiles/system.nix -A bootFiles --arg profile ../hosts/<Host>/default.nix
#
# UKI 与 bootFiles 由 framework 的 boot.loader.uki 选项生成
# （framework/modules/boot/loader.nix），这里只暴露构建结果。
{
  profile ? ../../hosts/Legion/default.nix,
  system ? builtins.currentSystem,
}:
let
  sources = import ../../npins;
  # libbpf-sys 在 aarch64 上用 GCC 16 编译 vendored C 失败；与平板 host 的
  # systemd 配置使用同一套 LLVM 工具链修正。
  aarch64ScxOverlay = final: prev: {
    scx = prev.scx // {
      rustscheds = prev.scx.rustscheds.overrideAttrs (old: {
        env = (old.env or { }) // {
          CC = "${final.clang}/bin/clang";
          HOST_CC = "${final.clang}/bin/clang";
          CC_aarch64_unknown_linux_gnu = "${final.clang}/bin/clang";
          CFLAGS = "-include ${final.linuxHeaders}/include/linux/types.h -I${final.linuxHeaders}/include";
          CFLAGS_aarch64_unknown_linux_gnu = "-include ${final.linuxHeaders}/include/linux/types.h -I${final.linuxHeaders}/include";
          HOST_CFLAGS = "-include ${final.linuxHeaders}/include/linux/types.h -I${final.linuxHeaders}/include";
        };
      });
    };
  };
  pkgs = import sources.nixpkgs.outPath {
    inherit system;
    config.allowUnfree = true;
    overlays = [ (import ../../pkgs) ] ++ (if system == "aarch64-linux" then [ aarch64ScxOverlay ] else [ ]);
  };
  lib = pkgs.lib;
  self = import ../framework/default.nix;
  nixkits = sources.nixkits;

  sys = self.lib.mkSystem {
    inherit lib;
    specialArgs = {
      inherit nixkits;
      tb321fuSrc = sources.tb321fu.outPath;
      tb321fuNixpkgs =
        let
          lock = builtins.fromJSON (builtins.readFile "${sources.tb321fu.outPath}/flake.lock");
          nixpkgs = lock.nodes.nixpkgs.locked;
        in
        builtins.fetchTarball {
          inherit (nixpkgs) url;
          sha256 = nixpkgs.narHash;
        };
    };
    modules = [
      profile
      { nixpkgs.pkgs = pkgs; }
    ];
  };
in
{
  inherit (sys.config.system.build) toplevel bootFiles;
  # 关闭 UKI 的主机（如 tb321fu）没有 system.build.uki。
  uki = sys.config.system.build.uki or null;
  # nrs 在构建前把这些本地 substituter 导入 store。旧 generation 的
  # nix-daemon 仍使用旧 nix.conf，新 pin 的 tb321fu-nixos 缓存路径对它
  # 不可见；不先导入，平板会尝试本地构建新内核的 modules。
  fileSubstituters = lib.filter (s: lib.hasPrefix "file://" s) sys.config.nix.settings.substituters;
  inherit sys;
}
