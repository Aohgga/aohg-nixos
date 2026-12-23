# 录制时光标颜色修正：xdg-desktop-portal-umbriel 发送 BGRA/BGRx，
# 上游 GL 上传按 RGBA 处理，录出来的光标颜色会错。
{ pkgs, ... }:
let
  gpuScreenRecorder = pkgs.gpu-screen-recorder.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ../../../resources/patches/gpu-screen-recorder/cursor-bgra.patch ];
  });
in
{
  # systemd 的 programs.gpu-screen-recorder 会自动生成 setcap wrapper 并
  # 安装 slurp；dinit 版只有裸包，KMS 录制会因权限失败。
  security.wrappers.gsr-kms-server = {
    source = "${gpuScreenRecorder}/bin/gsr-kms-server";
    owner = "root";
    group = "root";
    setuid = false;
    capabilities = "cap_sys_admin+ep";
  };

  environment.systemPackages = [
    gpuScreenRecorder
    pkgs.slurp
  ];
}
