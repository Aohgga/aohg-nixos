# 让官方 Noctalia Greeter 客户端跑在 UMBRIEL 下，加入 layer-shell 和客户端
# 内置屏幕键盘；不使用上游自带的 wlroots compositor。
# wlr-layer-shell 协议 XML 的 namespace 参数是 C++ 关键字，构建时改名后再
# 生成头文件（不影响协议线格式）。
{
  lib,
  noctalia-greeter,
  wlr-protocols,
  ...
}:

noctalia-greeter.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ ./0001-layer-shell-text-input.patch ];

  nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ wlr-protocols ];

  postPatch = (old.postPatch or "") + ''
    cp ${wlr-protocols}/share/wlr-protocols/unstable/wlr-layer-shell-unstable-v1.xml protocols/
    sed -i 's/<arg name="namespace" type="string"/<arg name="layer_namespace" type="string"/' \
      protocols/wlr-layer-shell-unstable-v1.xml
  '';
})
