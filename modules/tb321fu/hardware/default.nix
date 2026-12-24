# TB321FU 的设备基础层。内核、固件和资源来自 tb321fu flake 输入；
# 这里只保留 dinit 可直接使用的内容，systemd 服务在后续模块中移植。
{
  lib,
  pkgs,
  tb321fuSrc,
  tb321fuNixpkgs,
  ...
}:
let
  tbBuildPkgs = import tb321fuNixpkgs { system = "x86_64-linux"; };
  tbKernel = import "${tb321fuSrc}/pkgs/kernel" {
    pkgs = tbBuildPkgs.pkgsCross.aarch64-multiplatform;
  };
  tbFirmware = pkgs.callPackage "${tb321fuSrc}/modules/hardware/firmware" { };
  earlyFirmware =
    map (name: "qcom/sm8650/lenovo/tb321fu/${name}") (
      import "${tb321fuSrc}/modules/hardware/firmware/early-files.nix"
    )
    ++ [
      "qcom/gen70900_sqe.fw"
      "qcom/gmu_gen70900.bin"
      "qca/hmtnv20_Kirby_row.bin"
      "qca/hmtbtfw20.tlv"
    ];
  tbDeviceTree = pkgs.deviceTree.applyOverlays "${tbKernel}/dtbs" [
    {
      name = "tb321fu-rtc-offset";
      filter = "sm8650-lenovo-tb321fu.dtb";
      dtboFile = pkgs.runCommand "tb321fu-rtc-offset.dtbo" { } ''
        ${pkgs.dtc}/bin/dtc -@ -I dts -O dtb -o $out \
          ${tb321fuSrc}/pkgs/kernel/dts/tb321fu-rtc-offset-overlay.dts
      '';
    }
    {
      name = "tb321fu-thermal-listeners";
      filter = "sm8650-lenovo-tb321fu.dtb";
      dtboFile = pkgs.runCommand "tb321fu-thermal-listeners.dtbo" { } ''
        ${pkgs.dtc}/bin/dtc -@ -I dts -O dtb -o $out \
          ${tb321fuSrc}/pkgs/kernel/dts/tb321fu-thermal-listeners-overlay.dts
      '';
    }
  ];
  userdata = "/dev/disk/by-partlabel/userdata";
in
{
  # 本机实际使用 tb321fu flake 输入里的内核，本地的 pkgs/tb321fu/kernel
  # 不参与构建；把补丁作为额外内核补丁注入该输入的内核。
  boot.kernelPatches = [
    {
      name = "usb-typec-host-priority";
      patch = ../../../pkgs/tb321fu/kernel/patches-7.3.9/0005a-usb-typec-host-priority.patch;
    }
  ];

  boot.kernelPackages = pkgs.linuxPackagesFor tbKernel;

  nix.settings.substituters = lib.mkAfter [ "file://${tb321fuSrc}/prebuilt/kernel" ];
  nix.settings.trusted-public-keys = lib.mkAfter [
    "tb321fu-kernel-1:4X0Yhf5R3jGSruVWJUKydMq3RVMrpCeI6IZTAqh0Ijs="
  ];
  hardware.firmware = [ tbFirmware ];
  hardware.enableRedistributableFirmware = true;
  hardware.graphics.enable = true;
  hardware.bluetooth.enable = true;
  hardware.bluetooth.settings.General.Name = "tb321fu";

  boot.initrd.availableKernelModules = [ "btrfs" ];
  boot.initrd.kernelModules = [ "btrfs" ];
  boot.initrd.extraFirmwarePaths = earlyFirmware;
  boot.initrd.allowMissingModules = true;

  boot.loader.deviceTree = "${tbDeviceTree}/qcom/sm8650-lenovo-tb321fu.dtb";

  boot.kernelParams = [
    "console=ttyMSM0,115200n8"
    "console=tty1"
    "panic=10"
    "efi=novamap"
  ];

  fileSystems."/" = {
    device = userdata;
    fsType = "btrfs";
    options = [
      "rw"
      "noatime"
    ];
  };
  fileSystems."/nix" = {
    device = userdata;
    fsType = "btrfs";
    neededForBoot = true;
    options = [
      "subvol=nix"
      "compress=zstd:3"
      "noatime"
    ];
  };
  fileSystems."/home" = {
    device = userdata;
    fsType = "btrfs";
    neededForBoot = true;
    options = [
      "subvol=home-root"
      "compress=zstd:3"
      "noatime"
    ];
  };
  fileSystems."/persistent" = {
    device = userdata;
    fsType = "btrfs";
    neededForBoot = true;
    options = [
      "subvol=persistent"
      "compress=zstd:3"
      "noatime"
    ];
  };
  fileSystems."/persist-home" = {
    device = userdata;
    fsType = "btrfs";
    neededForBoot = true;
    options = [
      "subvol=home-persist"
      "compress=zstd:3"
      "noatime"
    ];
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-partlabel/super";
    fsType = "vfat";
    neededForBoot = true;
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  # 镜像里的预置 Nix store 可能没有对应的 Nix 数据库记录；
  # 在 nix-daemon 启动前，仅在当前系统尚无效时加载注册表。
  dinit.services.tb321fu-nix-store-registration = {
    type = "scripted";
    command = pkgs.writeShellScript "tb321fu-nix-store-registration" ''
      set -eu
      current="$(${pkgs.coreutils}/bin/readlink -f /run/current-system || true)"
      if [ -r /nix/nix-path-registration ] \
        && [ -n "$current" ] \
        && ! ${pkgs.nix}/bin/nix-store --check-validity "$current" >/dev/null 2>&1; then
        ${pkgs.nix}/bin/nix-store --load-db < /nix/nix-path-registration
      fi
    '';
    depends-on = [ "local-fs" ];
    before = [ "nix-daemon" ];
    restart = false;
    "log-type" = "buffer";
  };
}
