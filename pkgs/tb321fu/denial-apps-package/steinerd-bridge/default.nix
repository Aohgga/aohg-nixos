# 自定义原因：Denial 通过 Phonewave 的 steinerd D-Bus API 读取自动旋转、
# 光线和接近传感器，而本机传感器栈由 TB321FU 的 iio-sensor-proxy 提供；
# 这里创建桥接包，把两者的 D-Bus 接口连接起来。
# Denial v0.7.3 reads auto-rotation (and light/proximity) from Phonewave's
# steinerd D-Bus API.  This tablet's sensor stack is exposed through the
# custom TB321FU iio-sensor-proxy; bridge the two.
{ pkgs }:

let
  python = pkgs.python3.withPackages (ps: [ ps."dbus-next" ]);
  script = pkgs.writeScriptBin "tb321fu-steinerd-bridge" ''
    #!${python}/bin/python3
    ${builtins.readFile ./bridge.py}
  '';
in

pkgs.symlinkJoin {
  name = "tb321fu-steinerd-bridge";
  paths = [ script ];
  postBuild = ''
    install -Dm644 ${./org.steinerd.conf} \
      $out/share/dbus-1/system.d/org.steinerd.conf
  '';
}
