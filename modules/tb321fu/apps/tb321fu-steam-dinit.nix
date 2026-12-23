# Valve 的 ARM64 Steam 客户端与 FEX 的 x86 guest root（dinit）。
#
# guest root 是 FEX 项目官方的 ArchLinux x86 root，首次启动后下载，不进
# Nix store。systemd 版用 service + timer + mount unit，这里用一个后台
# 循环服务做同样的事。
{
  lib,
  pkgs,
  ...
}:
let
  imageName = "ArchLinux-2026-08-11.ero";
  imageUrl = "https://rootfs.fex-emu.gg/ArchLinux/2026-08-11/ArchLinux.ero";
  imageSize = 2184523776;
  imageSha256 = "b035dcfe31a3d8e7ee497f2809caa11bf3a85bc68d707c7621d7433839d19ff2";
  imageDir = "/var/lib/denial-fex-guestos";
  imagePath = "${imageDir}/${imageName}";
  guestRoot = "/usr/share/guestos/fex-mesa";

  ensureGuestRoot = pkgs.writeShellScript "denial-fex-guestos" ''
    set -eu
    dir=${imageDir}
    image=${imagePath}
    mkdir -p "$dir"

    if [ ! -e "$image" ]; then
      echo "fetching ${imageUrl} (${toString imageSize} bytes)"
      ${pkgs.curl}/bin/curl -fsSL --retry 60 --retry-delay 10 \
        --retry-all-errors -C - -o "$image.part" "${imageUrl}"
      [ "$(${pkgs.coreutils}/bin/stat -c %s "$image.part")" = "${toString imageSize}" ] || {
        echo "size differs from the pinned one; starting over next time" >&2
        rm -f "$image.part"
        exit 1
      }
      echo "${imageSha256}  $image.part" | ${pkgs.coreutils}/bin/sha256sum -c --quiet || {
        echo "SHA-256 differs from the pinned one; deleted" >&2
        rm -f "$image.part"
        exit 1
      }
      mv "$image.part" "$image"
      sync
    fi

    # 旧版本钉住的镜像；如果它还挂载着，就留到下次启动换掉。
    for old in "$dir"/*.ero "$dir"/*.ero.part; do
      case "$old" in
        "$image"|"$image.part") ;;
        *) rm -f "$old" ;;
      esac
    done

    if [ -e "$image" ] &&
       ! ${pkgs.util-linux}/bin/mountpoint -q ${guestRoot}; then
      mkdir -p ${guestRoot}
      ${pkgs.util-linux}/bin/mount -t erofs -o ro,nodev "$image" ${guestRoot} || true
    fi
  '';
in
{
  environment.systemPackages = [
    pkgs.tb321fu-steam
    pkgs.tb321fu-steam.run
  ];

  # ARM64 平板不支持 32 位图形/音频；与官方 Steam 模块的默认值相反。
  hardware.graphics.enable32Bit = lib.mkForce false;
  programs.pipewire.alsa.support32Bit = lib.mkForce false;

  # FEX 注册 x86 二进制，guest root 是 EroFS 镜像。
  boot.kernelModules = [
    "erofs"
    "binfmt_misc"
  ];

  dinit.services.denial-fex-guestos = {
    type = "process";
    command = pkgs.writeShellScript "denial-fex-guestos-loop" ''
      # 与 systemd timer 的 OnBootSec=45s、OnUnitActiveSec=10min 一致。
      ${pkgs.coreutils}/bin/sleep 45
      while true; do
        ${ensureGuestRoot} || true
        ${pkgs.coreutils}/bin/sleep 600
      done
    '';
    depends-on = [ "local-fs" ];
    restart = true;
    "restart-delay" = 10;
    "log-type" = "buffer";
  };

  # FEX guest root 与 Steam 客户端运行数据。
  aohg.persistence.system.directories = [
    "/usr/share/guestos"
    "/var/lib/denial-fex-guestos"
  ];
  aohg.persistence.home.directories = [ ".steam" ];
}
