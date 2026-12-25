# nix-update 的入口：nix-update 会把 -f 指向的文件当函数调用，根目录的
# default.nix 返回的是 attrset，所以单独放一个只包含需要跟上游版本的包集合。
# 取 unwrapped 的版本：glide 和 zen 的定位都在 wrapFirefox 里，指向 store，
# 改不了。包名列表在仓库根 pkgs/updatable.txt（nrs bump / nrs update 运行时读取）。
{
  system ? builtins.currentSystem,
}:
let
  inputs = import ../.tack;
  pkgsFor = system: import inputs.nixpkgs.outPath {
    inherit system;
    config.allowUnfree = true;
    overlays = [ (import ../pkgs) ];
  };
  pkgs = pkgsFor system;
in
{
  # BoltTorrent 只支持 aarch64；依赖检测也固定按 aarch64 求值。
  bolttorrent = (pkgsFor "aarch64-linux").bolttorrent;
  bookokrat = pkgs.bookokrat;
  elyoffice = pkgs.elyoffice;
  elyterminal = pkgs.elyterminal;
  glide = pkgs.callPackage ../pkgs/glide { };
  go-musicfox = pkgs.go-musicfox;
  helium = pkgs.helium;
  reims-vgpu = pkgs.reims-vgpu;
  zen-browser = (pkgs.callPackage ../pkgs/zen { }).unwrapped;
}
