# 构建一个 dinit 系统及其 systemd-boot/UKI 条目。
#
# 本仓库中每个主机共用此文件：
#   nix-build profiles/system.nix -A bootFiles --arg profile ./hosts/<Host>/profiles/dsh.nix
#
# 最初是为 Legion 写的；与主机相关的部分（plymouth 主题的样式、
# 启动画面帧、cmdline）来自各 profile 模块。
#
#   nix-build profiles/system.nix -A bootFiles
#   nix-build profiles/system.nix -A bootFiles \
#     --arg profile ./hosts/Legion/profiles/console.nix   # 仅用控制台首次启动
#   sudo mkdir -p /boot/dinit
#   sudo cp result/dinit/bzImage result/dinit/initrd /boot/dinit/
#   sudo cp result/loader/entries/dinit.conf /boot/loader/entries/
#
# 该条目会传入 init=<toplevel>/init，也就是脚本化 stage 1
# 执行 switch_roots 进入的目录。保留现有的 NixOS 条目作为后备。
{
  profile ? ../hosts/Legion/profiles/dsh.nix,
}:
let
  sources = import ../.tack;
  # NVIDIA 需要 unfree；如果你用自己的包集构建，请调整这里。
  pkgs = import sources.nixpkgs.outPath {
    config.allowUnfree = true;
  };
  lib = pkgs.lib;
  # framework（modules/lib/overlays）现在放在本仓库的 framework/ 目录里
  self = import ../framework/default.nix;

  sys = self.lib.finixSystem {
    inherit lib;
    modules = [
      profile
      { nixpkgs.pkgs = pkgs; }
    ];
  };

  cfg = sys.config;

  # cmdline 必须携带 `boot.kernelParams`（nvidia-drm.modeset=1 以及
  # 其他模块添加的内容）；把它写死会悄悄丢掉这些参数，使 NVIDIA GPU
  # 缺少 KMS/PRIME，导致会话和 mpv 无法使用它。
  bootCmdline = lib.concatStringsSep " " (
    lib.unique (
      [
        "console=tty0"
        "quiet"
        "splash"
        "loglevel=3"
      ]
      # `nvidia-drm.fbdev=1` 由 nvidia 模块添加，但 580 驱动
      # 已把 fbdev 默认为 Y（/sys/module/nvidia_drm/parameters/fbdev），
      # 因此只需显式传入 modeset。
      ++ lib.filter (p: p != "nvidia-drm.fbdev=1") cfg.boot.kernelParams
    )
    ++ [ "init=${cfg.system.topLevel}/init" ]
  );
  kernel = cfg.boot.kernelPackages.kernel;
  kernelImage = "${kernel}/${kernel.target or kernel.stdenv.hostPlatform.linux-kernel.target}";

  # UKI 启动画面：黑色背景 + NixOS 雪花，作为 .splash 段嵌入
  # （由 systemd stub 在 initrd 运行前显示）。stub 把屏幕填黑，并把这张
  # 1280x720 的 BMP 以 1:1 居中显示，所以画面就是“黑底 + 居中
  # 的 220px 雪花”。请让它与 hosts/Legion/nixos/system/boot.nix 里
  # plymouth 的 `legion` 主题保持同步，该主题在黑色背景上以相同尺寸
  # 绘制同一朵雪花（不带 BGRT 固件 logo），从而让 stub -> plymouth
  # 的交接无缝。
  ukiSplash = pkgs.runCommand "legion-uki-splash.bmp" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    convert -size 1280x720 xc:'#000000' \
      \( ${pkgs.nixos-icons}/share/icons/hicolor/1024x1024/apps/nix-snowflake-white.png -resize 220x220 \) \
      -gravity center -composite \
      BMP3:$out
  '';

  ukiOsRelease = pkgs.writeText "legion-uki-os-release" ''
    NAME="Legion"
    ID=nixos
    PRETTY_NAME="Legion (dinit)"
    VERSION="rolling"
  '';

  # 单个 EFI 二进制：kernel + 我们的 initrd（含 plymouth）+ cmdline。
  # `quiet`/`loglevel=3` 可避免 fbcon 的延迟接管在 plymouth 绘制之前触发：
  # 否则任何 KERN_ERR 及以下级别的内容（例如本 BIOS 的
  # "ACPI BIOS Error (bug): Could not resolve symbol [...]" 刷屏，属于
  # level 3）都会被写到控制台、绑定 fbcon 并在启动画面上覆盖
  # 文字；stage-1/2 脚本也不再向 /dev/console 写启动消息。
  # 错误仍会记录到 dmesg 和 /var/log/messages。
  # i915 在 stage 1 中加载（boot.initrd.kernelModules），且 stage-1
  # 脚本会预置 /run/udev/data，因此 plymouth 从一开始就在 i915 上绘制。
  uki = pkgs.runCommand "legion-uki" { } ''
    mkdir -p $out
    ${pkgs.buildPackages.systemdUkify}/lib/systemd/ukify build \
      --linux ${kernelImage} \
      --initrd ${cfg.boot.initrd.package}/initrd \
      --cmdline "${bootCmdline}" \
      --os-release @${ukiOsRelease} \
      --splash ${ukiSplash} \
      --stub ${pkgs.buildPackages.systemdUkify}/lib/systemd/boot/efi/linuxx64.efi.stub \
      --uname ${kernel.modDirVersion} \
      --output $out/legion.efi
  '';

  bootFiles = pkgs.runCommand "legion-dinit-boot" { } ''
    mkdir -p $out/dinit $out/loader/entries
    cp ${kernelImage} $out/dinit/bzImage
    cp ${cfg.boot.initrd.package}/initrd $out/dinit/initrd
    cp ${uki}/legion.efi $out/dinit/uki.efi
    cat > $out/loader/entries/dinit.conf <<EOF
    title NixOS (dinit)
    linux /dinit/bzImage
    initrd /dinit/initrd
    options ${bootCmdline}
    EOF
    chmod 0644 $out/loader/entries/dinit.conf $out/dinit/bzImage $out/dinit/initrd
  '';
in
{
  inherit (cfg.system.build) toplevel;
  inherit bootFiles uki sys;
}
