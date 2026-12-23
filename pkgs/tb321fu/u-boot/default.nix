# TB321FU 的 boot_a 由 ABL 启动 U-Boot；U-Boot 从 super 的 4K-sector FAT
# 加载 systemd-boot。这里按 dianqk/nixos-android-devices 的 SM8650 经验
# 移植 U-Boot v2026.10，并生成可直接写入 boot_a 的 Android boot 镜像。
{
  pkgs,
  buildPkgs,
  lib,
}:
let
  defconfig = "qcom_defconfig";
  configText = builtins.readFile ./tb321fu/tb321fu.config;

  # 复用参考实现的共享修好：无主机时 ACM 控制台不阻塞、按键事件、
  # SPMI/PMIC GPIO 输入、simplefb 属性、SM8650 USB/UFS 时钟与 UFS OPP。
  # PM8550B 驱动不启用；TB321FU 的 eUSB2 伙伴是 NXP PTN3222，由
  # 0011 补丁在 SM8650 eUSB2 HS PHY 上直接初始化。
  firmware =
    (pkgs.buildUBoot {
      pname = "u-boot-tb321fu";
      inherit defconfig;
      extraPatches = [
        ./patches/0001-acm-stop-cancelled-rx.patch
        ./patches/0002-acm-nonblocking-console.patch
        ./patches/0003-button-kbd-events.patch
        ./patches/0004-spmi-single-byte.patch
        ./patches/0005-pmic-gpio-input-state.patch
        ./patches/0006-simplefb-optional-properties.patch
        ./patches/0007-acm-initialize-stdio.patch
        ./patches/0008-sm8650-boot-clocks.patch
        ./patches/0009-ufs-opp-table.patch
        ./patches/0010-fdt-copy-destination.patch
        ./patches/0011-phy-ptn3222.patch
      ];
      extraConfig = configText;
      configurePhase = ''
        runHook preConfigure
        make ${defconfig}
        scripts/kconfig/merge_config.sh -m .config board/qualcomm/qcom-phone.config
        printf '%s' ${lib.escapeShellArg configText} >> .config
        make olddefconfig
        runHook postConfigure
      '';
      filesToInstall = [
        "u-boot-nodtb.bin"
        "u-boot.bin"
        "u-boot.dtb"
        ".config"
      ];
      extraMeta.platforms = [ "aarch64-linux" ];
    }).overrideAttrs
      (old: {
        # buildUBoot 的 nativeBuildInputs 不含 xxd，而 env 生成需要它。
        nativeBuildInputs = old.nativeBuildInputs ++ [ buildPkgs.xxd ];
        postPatch = (old.postPatch or "") + ''
          install -m 644 ${./tb321fu/sm8650-lenovo-tb321fu.dts} \
            dts/upstream/src/arm64/qcom/sm8650-lenovo-tb321fu.dts
          install -m 644 ${./tb321fu/sm8650-lenovo-tb321fu-u-boot.dtsi} \
            arch/arm/dts/sm8650-lenovo-tb321fu-u-boot.dtsi
          install -m 644 ${./tb321fu/tb321fu.env} \
            board/qualcomm/tb321fu.env
        '';
      });

  # boot 分区有 96 MiB；TB321FU 的 ABL 使用 v3 头和 AVB footer，无 ramdisk、
  # 无 boot-image DTB。U-Boot 使用 u-boot.bin 内部自带的控制 DTB，内存由
  # ABL 经外部 FDT 提供（内置 DTS 不写 /memory）。
  # 注意：Zaviya 的 Gen 4 经验说明 Lenovo ABL 即使解锁也要求 boot 镜像带
  # AVB footer；TB321FU 的已知可启动镜像同样带 footer。因此镜像末尾
  # 用 AOSP 公共测试密钥添加 AVB hash footer（分区大小按 boot_a 的 96 MiB），
  # 签名密钥只用于满足 footer 结构，不依赖原厂私钥。
  bootImage =
    buildPkgs.runCommand "tb321fu-u-boot.img"
      {
        nativeBuildInputs = [
          buildPkgs.android-tools
          buildPkgs.gzip
          buildPkgs.openssl
        ];
        passthru = { inherit firmware; };
      }
      ''
        # u-boot.bin 已包含控制 DTB；ABL 的 v3 启动镜像不带 boot-image DTB。
        gzip -n -c ${firmware}/u-boot.bin > kernel
        mkbootimg \
          --header_version 3 \
          --os_version 13.0.0 \
          --os_patch_level 2023-04 \
          --kernel kernel \
          --cmdline "" \
          -o boot.img
        avbtool add_hash_footer \
          --image boot.img \
          --partition_size 100663296 \
          --partition_name boot \
          --algorithm SHA256_RSA4096 \
          --key ${./tb321fu/testkey_rsa4096.pem}
        cp boot.img $out
        test "$(head -c 8 "$out")" = 'ANDROID!'
        size=$(stat -c %s "$out")
        test "$size" -le 100663296 || {
          echo "boot image is $size bytes; boot_a is 96 MiB" >&2
          exit 1
        }
      '';
in
bootImage
