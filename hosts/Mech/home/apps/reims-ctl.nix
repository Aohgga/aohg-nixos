# 用户模块：reims-ctl 的包装脚本。
{ lib, pkgs, ... }:
{
  packages = [
    (pkgs.writeShellScriptBin "reims-ctl" ''
      export LD_LIBRARY_PATH=${
        lib.makeLibraryPath [
          pkgs.wayland
          pkgs.libxkbcommon
          pkgs.libx11
          pkgs.libxext
          pkgs.libxrandr
          pkgs.libxcursor
          pkgs.libxi
          pkgs.libxfixes
          pkgs.libxscrnsaver
          pkgs.libxtst
          pkgs.libdecor
          pkgs.libGL
          pkgs.libdrm
          pkgs.libgbm
          pkgs.vulkan-loader
        ]
      }:/run/opengl-driver/lib''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}
      exec "$HOME/.cargo/bin/reims-ctl" "$@"
    '')
  ];
}
