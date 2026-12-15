# 构建一个 dinit 系统及其 UKI/启动文件。
#
# 每个主机共用此文件（主机名等从配置里读）：
#   nix-build profiles/system.nix -A bootFiles --arg profile ./hosts/<Host>/profiles/dsh.nix
#
# UKI 与 bootFiles 由 framework 的 boot.loader.uki 选项生成
# （framework/modules/boot/loader.nix），这里只暴露构建结果。
{
  profile ? ../hosts/Legion/profiles/dsh.nix,
}:
let
  sources = import ../.tack;
  pkgs = import sources.nixpkgs.outPath {
    config.allowUnfree = true;
    overlays = [ (import ../pkgs) ];
  };
  lib = pkgs.lib;
  self = import ../framework/default.nix;

  sys = self.lib.mkSystem {
    inherit lib;
    modules = [
      profile
      { nixpkgs.pkgs = pkgs; }
    ];
  };
in
{
  inherit (sys.config.system.build) toplevel bootFiles uki;
  inherit sys;
}
