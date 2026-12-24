# bootloader 安装参数 + UKI 生成。
#
# nrs（config/system/tools/nrs.nix）是启动项的安装器，这里把它的参数做成
# 选项，并生成 /etc/nrs/bootloader.conf 供 nrs 读取；环境变量仍然可以
# 临时覆盖（NRS_KEEP / NRS_BOOT_BASE 等）。
#
# boot.loader.uki.enable = true 时，系统构建直接生成 UKI 与 bootFiles
# （nrs build/switch 只安装这些产物），不再单独构建 classic 条目。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.boot.loader;
  uki = cfg.uki;

  kernel = config.boot.kernelPackages.kernel;
  kernelImage = "${kernel}/${kernel.target or kernel.stdenv.hostPlatform.linux-kernel.target}";

  # cmdline：boot.kernelParams + init= + 固定的控制台参数（与旧
  # profiles/system.nix 相同；quiet/loglevel=3 避免 fbcon 在 plymouth
  # 绘制前接管控制台）。
  bootCmdline =
    if uki.cmdline != null then
      uki.cmdline
    else
      lib.concatStringsSep " " (
        lib.unique (
          [
            "console=tty0"
            "quiet"
            "splash"
            "loglevel=3"
          ]
          ++ lib.filter (p: p != "nvidia-drm.fbdev=1") config.boot.kernelParams
          ++ [ "init=${config.system.topLevel}/init" ]
        )
      );

  osRelease = pkgs.writeText "dinit-uki-os-release" ''
    NAME="${config.networking.hostName}"
    ID=nixos
    PRETTY_NAME="${config.networking.hostName} (dinit)"
    VERSION="rolling"
  '';

  # UKI 的 .splash 帧（BMP）：黑色背景 + 居中的 220px NixOS 雪花，
  # 与 plymouth 主题（config/system/boot/plymouth.nix）一致，stub ->
  # plymouth 的交接是无缝的。
  ukiSplash =
    pkgs.runCommand "dinit-uki-splash.bmp"
      {
        nativeBuildInputs = [ pkgs.imagemagick ];
      }
      ''
        # 括号隔离：-resize 只作用于雪花，否则 ImageMagick 会把
        # ${toString uki.splashWidth}x${toString uki.splashHeight}
        # 的黑色画布也缩到 220x220（雪花上下被裁）。
        convert -size ${toString uki.splashWidth}x${toString uki.splashHeight} xc:black \
          \( ${pkgs.nixos-icons}/share/icons/hicolor/1024x1024/apps/nix-snowflake-white.png \
          -resize 220x220 \) -gravity center -composite "$out"
      '';

  ukiPkg = pkgs.runCommand "dinit-uki" { } ''
    mkdir -p $out
    ${pkgs.buildPackages.systemdUkify}/lib/systemd/ukify build \
      --linux ${kernelImage} \
      --initrd ${config.boot.initrd.package}/initrd \
      --cmdline ${lib.escapeShellArg bootCmdline} \
      --os-release @${osRelease} \
      ${lib.optionalString (uki.splash != null) "--splash ${uki.splash} "} \
      --stub ${pkgs.buildPackages.systemdUkify}/lib/systemd/boot/efi/linuxx64.efi.stub \
      --uname ${kernel.modDirVersion} \
      --output $out/uki.efi
  '';

  installBoot = pkgs.writeShellScript "dinit-boot-install" ''
    set -eu
    gen="''${1:?usage: install <generation> <boot-base> <entries-dir> <loader-conf> <machine-id> [commit-default]}"
    base="''${2:?}"
    entries="''${3:?}"
    loader_conf="''${4:?}"
    machine_id="''${5:-}"
    commit_default="''${6:-1}"

    bootfiles=$(cd "$(dirname "$0")" && pwd)
    built=$(date +%Y-%m-%d)
    pretty=""
    if [ -r /etc/os-release ]; then
      # shellcheck disable=SC1091
      . /etc/os-release 2>/dev/null || true
      pretty="''${VERSION:-}"
    fi

    mkdir -p "$base/gen-$gen" "$entries"
    cp -r "$bootfiles/dinit/." "$base/gen-$gen/"
    tmp=$(mktemp)
    sed -e "s|@GEN@|$gen|g" -e "s|@BUILT@|$built|g" -e "s|@PRETTY@|$pretty|g" \
        -e "s|@MACHINE_ID@|$machine_id|g" "$bootfiles/loader/entries/dinit.conf" >"$tmp"
    { cat "$tmp"; [ -z "$machine_id" ] || echo "machine-id $machine_id"; } >"$entries/dinit-gen-$gen.conf"
    rm -f "$tmp"

    if [ "$commit_default" = 1 ]; then
      if [ -f "$loader_conf" ]; then
        sed -i -e '/^default[[:space:]]/d' -e '/^timeout[[:space:]]/d' \
          -e '/^console-mode[[:space:]]/d' "$loader_conf"
      else
        echo "# managed by dinit-boot-install" >"$loader_conf"
      fi
      {
        echo "default dinit-gen-$gen.conf"
        echo "timeout ''${NRS_TIMEOUT:-3}"
        echo "console-mode ''${NRS_CONSOLE_MODE:-max}"
      } >>"$loader_conf"
    fi
  '';

  bootFiles =
    if uki.enable then
      pkgs.runCommand "dinit-boot" { } ''
        mkdir -p $out/dinit $out/loader/entries
        cp ${ukiPkg}/uki.efi $out/dinit/${uki.fileName}
        cp ${installBoot} $out/install
        cat > $out/loader/entries/dinit.conf <<EOF
        title NixOS (Generation @GEN@ dinit UKI @PRETTY@, built on @BUILT@)
        version @GEN@
        efi /dinit/gen-@GEN@/${uki.fileName}
        sort-key nixos-dinit
        EOF
      ''
    else
      pkgs.runCommand "dinit-boot" { } ''
        mkdir -p $out/dinit $out/loader/entries
        cp ${kernelImage} $out/dinit/bzImage
        cp ${config.boot.initrd.package}/initrd $out/dinit/initrd
        ${lib.optionalString (cfg.deviceTree != null) ''
          cp ${cfg.deviceTree} $out/dinit/devicetree.dtb
        ''}
        cp ${installBoot} $out/install
        cat > $out/loader/entries/dinit.conf <<EOF
        title NixOS (Generation @GEN@ dinit @PRETTY@, built on @BUILT@)
        version @GEN@
        linux /dinit/gen-@GEN@/bzImage
        initrd /dinit/gen-@GEN@/initrd
        ${lib.optionalString (cfg.deviceTree != null) "devicetree /dinit/gen-@GEN@/devicetree.dtb"}
        options ${bootCmdline}
        sort-key nixos-dinit
        EOF
      '';
in
{
  options.boot.loader = {
    enable = lib.mkEnableOption "dinit bootloader entry management via nrs";

    maxGenerations = lib.mkOption {
      type = lib.types.ints.positive;
      default = 5;
      description = ''
        Number of generations kept in /boot and in the system profile
        (the old `NRS_KEEP`). systemd-boot lists every entry under
        /boot/loader/entries, so this is also the number of generations
        visible in the boot menu.
      '';
    };

    timeout = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 3;
      description = ''
        Seconds the systemd-boot menu waits before booting the default
        entry (`timeout` in loader.conf).
      '';
    };

    deviceTree = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Device tree blob passed to the kernel by classic boot entries.";
    };

    consoleMode = lib.mkOption {
      type = lib.types.str;
      default = "max";
      example = "keep";
      description = ''
        systemd-boot console resolution (`console-mode` in loader.conf).
        Valid values: a number, "auto", "max" (highest available mode) or
        "keep" (mode selected by firmware, the systemd default).
      '';
    };

    installBase = lib.mkOption {
      type = lib.types.str;
      default = "/boot/dinit";
      description = "Directory on /boot holding per-generation boot files.";
    };

    entriesDir = lib.mkOption {
      type = lib.types.str;
      default = "/boot/loader/entries";
      description = "systemd-boot entries directory.";
    };

    loaderConf = lib.mkOption {
      type = lib.types.str;
      default = "/boot/loader/loader.conf";
      description = "systemd-boot loader configuration file.";
    };

    historyFile = lib.mkOption {
      type = lib.types.str;
      default = "/nix/var/nix/nrs/history";
      description = "nrs generation history file.";
    };

    systemProfile = lib.mkOption {
      type = lib.types.str;
      default = "/nix/var/nix/profiles/system";
      description = "system profile updated by nrs.";
    };

    uki = {
      enable = lib.mkEnableOption "Unified Kernel Image (ukify) and its bootFiles";

      fileName = lib.mkOption {
        type = lib.types.str;
        default = "uki.efi";
        description = "File name of the UKI inside bootFiles/dinit and /boot.";
      };

      splash = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "BMP splash image embedded into the UKI (.splash section).";
      };

      splashWidth = lib.mkOption {
        type = lib.types.ints.positive;
        default = 1280;
        description = "Width of the generated default UKI splash BMP.";
      };

      splashHeight = lib.mkOption {
        type = lib.types.ints.positive;
        default = 720;
        description = "Height of the generated default UKI splash BMP.";
      };

      cmdline = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          Override the embedded kernel command line. null means:
          console=tty0 quiet splash loglevel=3 + boot.kernelParams + init=.
        '';
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      boot.loader.uki.splash = lib.mkDefault ukiSplash;
      environment.etc."nrs/bootloader.conf".text = ''
        max_generations=${toString cfg.maxGenerations}
        install_base=${cfg.installBase}
        entries_dir=${cfg.entriesDir}
        loader_conf_path=${cfg.loaderConf}
        history_path=${cfg.historyFile}
        system_profile_path=${cfg.systemProfile}
        timeout=${toString cfg.timeout}
        console_mode=${cfg.consoleMode}
      '';
    })
    {
      system.build.bootFiles = bootFiles;
    }
    (lib.mkIf uki.enable {
      system.build.uki = ukiPkg;
    })
  ];
}
