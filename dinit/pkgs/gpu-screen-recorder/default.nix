# 录制时光标颜色修正：xdg-desktop-portal-umbriel 发送 BGRA/BGRx，
# 上游 GL 上传按 RGBA 处理，录出来的光标颜色会错。
{ gpu-screen-recorder }:
gpu-screen-recorder.overrideAttrs (old: {
  patches = (old.patches or [ ]) ++ [ ./cursor-bgra.patch ];
})
