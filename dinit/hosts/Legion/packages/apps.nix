# Legion 主机使用的应用程序包。
{ pkgs, ... }:
let
  noctaliaSrc = (import ../../../.tack).noctalia.outPath;


  dshSrc = (import ../../../.tack)."deepseek-harness".outPath;

  dshPkg = (pkgs.extend (import (dshSrc + "/overlays/default.nix"))).dsh.dsh;



  # 在合成器环境之外启动的 kitty（DSH 服务、getty、
  # dinit 子进程）没有 WAYLAND_DISPLAY，会回退到 X11，从而失败。
  # 自动为当前 uid 拾取正在运行的 Wayland socket。

  # nixpkgs 的 umbriel 早于 dinit 会话集成；使用原 NixOS
  # 配置锁定的同一修订版
in
{
  # dsh TUI 和 dsh-web 服务共用同一个包；之前只装进服务，PATH 里
  # 没有 dsh 命令。
  environment.systemPackages = [ dshPkg ];

  _module.args = {
    inherit dshSrc dshPkg;
  };
}
