# Minimal, scripted stage 1 for dinit systems.
#
# Chimera/KaOS style scripted stage 1: the kernel starts a plain shell script
# that mounts the root filesystem and switch_roots into the stage-2 init.  No
# separate init process runs inside the initramfs.
#
#   kernel -> /init (this script) -> switch_root -> dinit stage 2
#
# It intentionally supports only the "simple" filesystems (tmpfs, ext4, xfs,
# btrfs, 9p, bind mounts).  LUKS/LVM/ZFS/network roots need an additional
# stage-1 script.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.dinit;
  initrdCfg = cfg.initrd;
  bindFilePaths = initrdCfg.bindFiles or [ ];

  pseudoFs = [
    "proc"
    "sysfs"
    "devtmpfs"
    "devpts"
  ];

  pathEnv = pkgs.buildEnv {
    name = "dinit-initrd-path";
    paths = [
      pkgs.busybox
      pkgs.bashNonInteractive
      (lib.hiPrio pkgs.util-linux)
      (lib.hiPrio pkgs.kmod)
    ]
    ++ lib.optional plymouthEnabled plymouthSettings.package
    ++ lib.optional (initrdCfg.wipeSubvolumes != [ ]) pkgs.btrfs-progs;
    pathsToLink = [ "/bin" ];
  };

  # Optional early graphical splash.  plymouthd is started by this script and
  # kept alive across switch_root (its /run is moved into the new root); stage
  # 2's plymouth-quit then asks it to exit before greetd claims DRM.
  plymouthSettings =
    if config.boot ? plymouth then
      config.boot.plymouth
    else
      {
        enable = false;
        package = null;
        theme = null;
        themePackages = [ ];
        showDelay = 0;
        extraConfig = "";
        font = null;
      };
  plymouthThemes =
    if plymouthSettings.package != null then
      pkgs.buildEnv {
        name = "plymouth-initrd-themes";
        paths = [ plymouthSettings.package ] ++ plymouthSettings.themePackages;
      }
    else
      null;
  plymouthEnabled = (cfg.initrd.plymouth or false) && (plymouthSettings.enable or false);
  plymouthConf = pkgs.writeText "plymouthd-initrd.conf" ''
    [Daemon]
    Theme=${plymouthSettings.theme}
    ThemeDir=${plymouthThemes}/share/plymouth/themes
    ShowDelay=${toString plymouthSettings.showDelay}
    DeviceTimeout=8
    ${plymouthSettings.extraConfig}
  '';
  plymouthFontsConf = pkgs.writeText "plymouth-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
        <dir>/etc/plymouth/fonts</dir>
    </fontconfig>
  '';
  initrdRelease = pkgs.writeText "initrd-release" "DINIT_INITRD=1\n";

  modulesClosure = pkgs.makeModulesClosure {
    rootModules = config.boot.initrd.availableKernelModules ++ config.boot.initrd.kernelModules;
    kernel = config.system.modulesTree;
    firmware = config.hardware.firmware;
    allowMissing = config.boot.initrd.allowMissingModules;
    extraFirmwarePaths = config.boot.initrd.extraFirmwarePaths;
  };

  fsList = lib.attrValues config.fileSystems;
  root = config.fileSystems."/" or (throw "dinit.initrd: fileSystems.\"/\" is required");

  optsOf = fs: lib.concatStringsSep "," (fs.options or [ ]);
  optArg = opts: if opts == "" then "" else " -o ${lib.escapeShellArg opts}";
  targetOf = fs: "/newroot${fs.mountPoint}";

  # Everything except / that is needed for boot.  Bind mounts are mounted in a
  # second pass because their source usually lives in another filesystem.
  others = lib.filter (fs: fs.mountPoint != "/" && fs.neededForBoot) fsList;
  isBind = fs: lib.elem "bind" (fs.options or [ ]);
  isBindFile = fs: lib.elem fs.mountPoint bindFilePaths;
  byDepth = a: b: lib.stringLength a.mountPoint < lib.stringLength b.mountPoint;
  mounts = lib.sort byDepth (lib.filter (fs: !(isBind fs)) others);
  binds = lib.sort byDepth (lib.filter isBind others);

  rootMount =
    if root.fsType == "tmpfs" then
      "mount -t tmpfs${optArg (optsOf root)} tmpfs /newroot"
    else
      ''
        modprobe ${lib.escapeShellArg root.fsType} 2>/dev/null || true
        mount -t ${lib.escapeShellArg root.fsType}${optArg (optsOf root)} "$(resolve_dev ${lib.escapeShellArg root.device})" /newroot
      '';

  wipeCode = lib.concatMapStrings (w: ''
    # btrfs-wipe: ${w.subvolume}
    log "btrfs-wipe: resetting ${w.subvolume}"
    mkdir -p ${lib.escapeShellArg w.mountDir}
    # initrd 里没有 udev，/dev/disk/by-uuid/* 这个符号链接不存在，必须先用
    # blkid 解析；并且显式挂 subvolid=5（top-level），否则挂到的是默认子卷，
    # 下面找不到 ${w.subvolume}。
    wipe_dev=$(resolve_dev ${lib.escapeShellArg w.device})
    wipe_mounted=0
    _try=0
    while [ "$_try" -lt 3 ]; do
      if mount -t btrfs -o subvolid=5 "$wipe_dev" ${lib.escapeShellArg w.mountDir} 2>/dev/null; then
        wipe_mounted=1
        break
      fi
      # 设备可能还没被内核扫描到，scan 后重试。
      btrfs device scan >/dev/null 2>&1 || true
      _try=$((_try + 1))
      sleep 1
    done
    if [ "$wipe_mounted" = 1 ]; then
      if [ -e ${lib.escapeShellArg "${w.mountDir}/${w.subvolume}"} ]; then
        mkdir -p ${lib.escapeShellArg "${w.mountDir}/${w.oldDir}"}
        # busybox 的 date 不支持 --date=@<epoch>，用当前 UTC 时间即可。
        ts=$(date -u "+%Y-%m-%d_%H:%M:%S")
        # 这个 initrd 可能没有 RTC 时间，多个启动会得到同一秒的时间戳；
        # 把 boot_id 加上，避免 old_roots/home_roots 下的目标目录重名。
        boot_id=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null || true)
        boot_id="''${boot_id%%-*}"
        [ -n "$boot_id" ] || boot_id="$$"
        ts="''${ts}_''${boot_id}"
        if ! mv ${lib.escapeShellArg "${w.mountDir}/${w.subvolume}"} "${w.mountDir}/${w.oldDir}/$ts"; then
          log "btrfs-wipe: could not move ${w.subvolume}"
        fi
      fi
      for i in $(find ${lib.escapeShellArg "${w.mountDir}/${w.oldDir}"} -mindepth 1 -maxdepth 1 -mtime +14 2>/dev/null); do
        btrfs subvolume delete --recursive "$i" 2>/dev/null || true
      done
      if ! btrfs subvolume create ${lib.escapeShellArg "${w.mountDir}/${w.subvolume}"}; then
        log "btrfs-wipe: could not create ${w.subvolume}"
      fi
      umount ${lib.escapeShellArg w.mountDir}
    else
      log "btrfs-wipe: could not mount ${w.device} (device=$wipe_dev)"
    fi
  '') initrdCfg.wipeSubvolumes;

  mountLine =
    fs:
    let
      target = targetOf fs;
      opts = optsOf fs;
    in
    if lib.elem fs.fsType pseudoFs then
      ""
    else
      ''
        mkdir -p ${lib.escapeShellArg target}
        modprobe ${lib.escapeShellArg fs.fsType} 2>/dev/null || true
        if ! mount -t ${lib.escapeShellArg fs.fsType}${optArg opts} "$(resolve_dev ${lib.escapeShellArg fs.device})" ${lib.escapeShellArg target}; then
          echo "dinit-initrd: failed to mount ${fs.mountPoint} (${fs.device})" > /dev/console
          exec sh
        fi
      '';

  bindLine =
    fs:
    let
      src = lib.escapeShellArg ("/newroot" + fs.device);
      dst = lib.escapeShellArg (targetOf fs);
      opts = lib.escapeShellArg (optsOf fs);
    in
    if isBindFile fs then
      ''
        _bind_src=${src}
        _bind_dst=${dst}
        _bind_opts=${opts}
        # A file bind must stay a file even when its persistent source has not
        # been created yet.  Treating a missing source as a directory would turn
        # ~/.gitconfig etc. into empty directories.  Older configs did create
        # those paths as empty directories; only an empty directory is safe to
        # replace with the file the config now declares, a non-empty one must
        # not be hidden.
        mkdir -p "$(dirname "$_bind_src")" "$(dirname "$_bind_dst")"
        for _bind_path in "$_bind_src" "$_bind_dst"; do
          if [ -d "$_bind_path" ]; then
            if ! rmdir "$_bind_path" 2>/dev/null; then
              echo "dinit-initrd: expected files for ${fs.mountPoint} (${fs.device})" > /dev/console
              exec sh
            fi
          fi
        done
        [ -e "$_bind_src" ] || : > "$_bind_src"
        [ -e "$_bind_dst" ] || : > "$_bind_dst"
        if ! mount -o "$_bind_opts" "$_bind_src" "$_bind_dst"; then
          echo "dinit-initrd: failed to bind ${fs.device} to ${fs.mountPoint}" > /dev/console
          exec sh
        fi
      ''
    else
      ''
        _bind_src=${src}
        _bind_dst=${dst}
        _bind_opts=${opts}
        # The source may not exist yet on a fresh filesystem (tmpfiles runs in
        # stage 2, too late).  For directories create both ends; file binds are
        # declared through dinit.initrd.bindFiles above.
        if [ -d "$_bind_src" ] || [ ! -e "$_bind_src" ]; then
          mkdir -p "$_bind_src" "$_bind_dst"
        else
          [ -d "$_bind_dst" ] && rmdir "$_bind_dst" 2>/dev/null || true
          mkdir -p "$(dirname "$_bind_src")" "$(dirname "$_bind_dst")"
          touch "$_bind_dst"
        fi
        if ! mount -o "$_bind_opts" "$_bind_src" "$_bind_dst"; then
          echo "dinit-initrd: failed to bind ${fs.device} to ${fs.mountPoint}" > /dev/console
          exec sh
        fi
      '';

  # The kernel only auto-loads modules through udev/mdevd hotplug, which this
  # minimal stage 1 does not run.  Load everything the initramfs shipped,
  # otherwise e.g. nvme/ahci modules stay unloaded and /dev/disk/by-uuid cannot
  # be resolved.
  kernelModules = lib.concatMapStrings (m: "modprobe ${lib.escapeShellArg m} 2>/dev/null || true\n") (
    lib.unique (config.boot.initrd.availableKernelModules ++ config.boot.initrd.kernelModules)
  );

  init = pkgs.writeShellScript "dinit-initrd-init" ''
    export PATH=/bin:/sbin

    dump_devices() {
      echo "dinit-initrd: block devices visible to the kernel:" > /dev/console
      ls -l /dev/sd* /dev/nvme* /dev/vd* /dev/mmcblk* 2>/dev/null > /dev/console || true
      echo "dinit-initrd: blkid output:" > /dev/console
      blkid 2>/dev/null | head -20 > /dev/console || true
    }

    # /dev/disk/by-* symlinks are normally created by udev/mdevd, which are
    # not running in this minimal stage 1.  Resolve them with blkid instead.
    resolve_dev() {
      dev="$1"
      case "$dev" in
        /dev/disk/by-uuid/*|/dev/disk/by-label/*|/dev/disk/by-partuuid/*|/dev/disk/by-partlabel/*)
          i=0
          while [ "$i" -lt 300 ]; do
            case "$dev" in
              /dev/disk/by-uuid/*) resolved=$(blkid -U "''${dev##*/}" 2>/dev/null) ;;
              /dev/disk/by-label/*) resolved=$(blkid -L "''${dev##*/}" 2>/dev/null) ;;
              /dev/disk/by-partlabel/*) resolved=$(blkid -t "PARTLABEL=''${dev##*/}" -o device 2>/dev/null) ;;
              *) resolved=$(blkid -t "PARTUUID=''${dev##*/}" -o device 2>/dev/null) ;;
            esac
            if [ -n "$resolved" ]; then
              echo "$resolved"
              return 0
            fi
            sleep 0.1
            i=$((i + 1))
          done
          echo "dinit-initrd: could not resolve $dev" > /dev/console
          dump_devices
          echo "$dev"
          ;;
        *) echo "$dev" ;;
      esac
    }

    mkdir -p /proc /sys /dev /dev/pts /run /newroot /tmp
    mount -t proc proc /proc
    mount -t sysfs sysfs /sys
    mount -t devtmpfs devtmpfs /dev 2>/dev/null || true
    mkdir -p /dev/pts /run /newroot
    mount -t devpts devpts /dev/pts 2>/dev/null || true
    mount -t tmpfs tmpfs /run 2>/dev/null || true
    mkdir -p /run/mount

    # stage-1 的消息同时写 /run/initrd.log：/run 会移动到新 root，
    # stage 2 和用户会话可以事后检查（/dev/console 的输出不落盘）。
    log() {
      echo "dinit-initrd: $*" > /dev/console
      echo "dinit-initrd: $*" >> /run/initrd.log 2>/dev/null || true
    }

    # Boot timing marker: /proc/uptime at the point the initrd script runs
    # (i.e. kernel + initrd unpacking).  `boottime` reads /run/boot/*.
    mkdir -p /run/boot
    read -r _boot_uptime _ < /proc/uptime 2>/dev/null && echo "$_boot_uptime" > /run/boot/initrd

    ${kernelModules}
    read -r _boot_uptime _ < /proc/uptime 2>/dev/null && echo "$_boot_uptime" > /run/boot/initrd-modules

    ${lib.optionalString plymouthEnabled ''
      # libudev (used by plymouth's device manager) only treats a device as
      # initialized when it has a /run/udev/data entry.  There is no udev in
      # stage 1, so seed the DRM cards; plymouth then uses the real KMS
      # device (i915, loaded via boot.initrd.kernelModules) straight away
      # instead of falling back to simpledrm / waiting for stage 2's udev.
      mkdir -p /run/udev/data
      for _drm_dev in /sys/class/drm/card[0-9]*/dev /sys/class/drm/renderD*/dev; do
        [ -e "$_drm_dev" ] && printf 'I:1\n' > "/run/udev/data/c$(cat "$_drm_dev")"
      done

      # Early graphical splash: start plymouthd now so it covers the whole
      # boot.  It only needs a framebuffer/DRM device; if neither exists the
      # daemon is skipped and stage 2 falls back to starting one.
      if [ -x /bin/plymouthd ] && { [ -e /dev/fb0 ] || [ -e /dev/dri/card0 ] || [ -e /dev/dri/card1 ]; }; then
        mkdir -p /run/plymouth
        # Keep plymouth's output off /dev/console: any console write binds
        # fbcon (deferred takeover) and paints boot text over the splash.
        # The file survives the switch to the real root (/run is moved) and is
        # the only place to see stage-1 plymouth errors.
        : > /run/plymouth/initrd.log
        timeout 8 /bin/plymouthd --mode=boot --graphical-boot --pid-file=/run/plymouth/pid >>/run/plymouth/initrd.log 2>&1 || true
        # The daemon creates its socket before daemonizing, but wait for it so
        # a show-splash request cannot be lost to a startup race.
        _i=0
        while [ "$_i" -lt 30 ]; do
          /bin/plymouth --ping >/dev/null 2>&1 && break
          sleep 0.1
          _i=$((_i + 1))
        done
        timeout 8 /bin/plymouth --show-splash >>/run/plymouth/initrd.log 2>&1 || true
      fi
    ''}

    stage2Init=/sbin/init
    for o in $(cat /proc/cmdline); do
      case "$o" in
        init=*) stage2Init="''${o#init=}" ;;
      esac
    done

    ${wipeCode}
    # rootMount may be several lines (modprobe + mount), so run it in a
    # subshell: `if ! a\nb; then` would be a syntax error.
    if ! (
      ${rootMount}
    ); then
      echo "dinit-initrd: failed to mount root (${root.device}, ${root.fsType})" > /dev/console
      exec sh
    fi
    read -r _boot_uptime _ < /proc/uptime 2>/dev/null && echo "$_boot_uptime" > /run/boot/initrd-root

    # /run must be a real mount before nested mounts such as /run/wrappers;
    # otherwise the stage-2 tmpfs on /run would cover them.  With the early
    # splash the initrd /run (holding the plymouth pid/socket) is moved into
    # the new root instead, so the daemon survives switch_root.
    ${lib.optionalString (!(config.fileSystems ? "/run") && !plymouthEnabled) ''
      mkdir -p /newroot/run
      mount -t tmpfs -o mode=0755 tmpfs /newroot/run
    ''}

    ${lib.concatMapStrings mountLine mounts}
    ${lib.concatMapStrings bindLine binds}

    # Copy after the bind mounts: /var/log is frequently a persistent bind
    # mount, and copying earlier would hide the log under that mount.
    if [ -e /run/initrd.log ]; then
      mkdir -p /newroot/var/log 2>/dev/null || true
      cp /run/initrd.log /newroot/var/log/initrd.log 2>/dev/null || true
    fi

    mkdir -p /newroot/proc /newroot/sys /newroot/dev /newroot/run

    ${lib.optionalString plymouthEnabled ''
      # Hand the daemon the new root and carry its /run across switch_root.
      if [ -e /run/plymouth/pid ]; then
        timeout 5 /bin/plymouth --newroot=/newroot >/dev/console 2>&1 || true
        mkdir -p /newroot/run
        mount --move /run /newroot/run 2>/dev/null || true
      fi
    ''}

    # mount(8) records x-gvfs-* options in /run/mount/utab (GIO uses them to
    # decide whether trashing is allowed).  Target paths were /newroot/... in
    # the initrd; rewrite them for stage 2 and carry utab into the new /run.
    if [ -e /run/mount/utab ]; then
      sed -i -e 's|=/newroot/|=/|g' /run/mount/utab
      if [ ! -e /newroot/run/mount/utab ]; then
        mkdir -p /newroot/run/mount
        cp /run/mount/utab /newroot/run/mount/utab
      fi
    fi
    if [ -e /newroot/run/mount/utab ]; then
      sed -i -e 's|=/newroot/|=/|g' /newroot/run/mount/utab
    fi

    if [ ! -x "/newroot$stage2Init" ]; then
      echo "dinit-initrd: $stage2Init is not executable" > /dev/console
      exec sh
    fi

    # Boot timing: mark the switch to stage 2 in the *new* root.  With the
    # early-splash path /run has already been moved to /newroot/run, so
    # writing /run/boot/switchroot would only recreate the abandoned initrd
    # root and the marker would never reach stage 2.
    mkdir -p /newroot/run/boot 2>/dev/null || true
    read -r _boot_uptime _ < /proc/uptime 2>/dev/null && echo "$_boot_uptime" > /newroot/run/boot/switchroot
    for _marker in initrd initrd-modules initrd-root; do
      [ -e "/run/boot/$_marker" ] && cp -f "/run/boot/$_marker" /newroot/run/boot/ 2>/dev/null || true
    done

    # Log to /dev/kmsg (level 7, i.e. dmesg-only): writing to /dev/console
    # would trigger fbcon's deferred takeover and paint boot text over the
    # splash that stage 1 is showing.
    echo "<7>dinit-initrd: switch_root to $stage2Init" > /dev/kmsg 2>/dev/null || true
    exec switch_root /newroot "$stage2Init"
  '';

  initrd = pkgs.makeInitrdNG {
    name = "dinit-initrd";
    compressor = config.boot.initrd.compressor;
    compressorArgs = config.boot.initrd.compressorArgs;
    prepend = config.boot.initrd.prepend;
    # nixpkgs 的 makeInitrdNG 新增 symlinks 参数后，callPackage 会把同名包
    # pkgs.symlinks 自动填进去；显式给空 attrset 恢复原本的默认行为。
    symlinks = { };
    contents = [
      {
        target = "/init";
        source = init;
      }
      {
        target = "/bin";
        source = "${pathEnv}/bin";
      }
      {
        target = "/sbin";
        source = "${pathEnv}/bin";
      }
      {
        target = "/lib";
        source = "${modulesClosure}/lib";
      }
      {
        target = "/etc/os-release";
        source = pkgs.writeText "os-release" ''
          PRETTY_NAME="NixOS - dinit stage 1"
        '';
      }
    ]
    ++ lib.optionals plymouthEnabled [
      # plymouthd, its renderers and the theme (the theme references its own
      # store paths, which make-initrd-ng keeps intact)
      {
        target = "/plymouth";
        source = plymouthSettings.package;
      }
      {
        target = "/plymouth-theme";
        source = plymouthThemes;
      }
      {
        target = "/etc/plymouth/plymouthd.conf";
        source = plymouthConf;
      }
      {
        target = "/etc/initrd-release";
        source = initrdRelease;
      }
      {
        target = "/etc/plymouth/fonts/${builtins.baseNameOf plymouthSettings.font}";
        source = plymouthSettings.font;
      }
      {
        target = "/etc/fonts/fonts.conf";
        source = plymouthFontsConf;
      }
    ];
  };
in
{
  options.boot.initrd.dinit = {
    tasks = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          freeformType = lib.types.attrsOf lib.types.anything;
        }
      );
      default = { };
      description = ''
        Initrd tasks declared by filesystem modules (LUKS/LVM/ZFS).  The
        scripted stage 1 does not implement them; the attribute set exists so
        those modules keep evaluating.
      '';
    };

    legacy = {
      services = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            freeformType = lib.types.attrsOf lib.types.anything;
          }
        );
        default = { };
        description = "Inert unported initrd definitions.";
      };
      run = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            freeformType = lib.types.attrsOf lib.types.anything;
          }
        );
        default = { };
        description = "Inert unported initrd definitions.";
      };
      settings = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Inert unported initrd definitions.";
      };
      readiness = lib.mkOption {
        type = lib.types.anything;
        default = null;
        description = "Inert unported initrd definitions.";
      };
      runlevel = lib.mkOption {
        type = lib.types.anything;
        default = null;
        description = "Inert unported initrd definitions.";
      };
    };
  };

  config = lib.mkIf (cfg.enable && initrdCfg.enable) {
    boot.initrd.package = lib.mkForce initrd;
    system.build.dinitInitrd = initrd;
  };
}
