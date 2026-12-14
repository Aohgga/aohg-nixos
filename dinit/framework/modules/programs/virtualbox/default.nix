{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.programs.virtualbox;

  # nixpkgs 的 virtualboxExtpack 是单个 .vbox-extpack 文件，buildEnv 不能
  # 直接把文件合并进 systemPackages。上游 NixOS 是把它作为 virtualbox
  # 的 override 参数（extensionPack）传进去，这里照做。
  virtualboxPkg = cfg.package.override {
    enableHardening = cfg.enableHardening;
    extensionPack = if cfg.enableExtensionPack then pkgs.virtualboxExtpack else null;
  };

  kernelModules = config.boot.kernelPackages.virtualbox.override {
    virtualboxHardened = virtualboxPkg;
  };

  devVBoxScript = pkgs.execline.writeScript "mdevd-vbox.el" "" ''
    # Usage: mdevd-vbox-usb.sh add|remove MAJOR MINOR SYSFS_PATH

    importas -u ACTION 1
    importas -u MAJOR 2
    importas -u MINOR 3
    importas -u SYSFS 4

    ifelse { test "$ACTION" = "add" } {
      redirfd -r 0 ''${SYSFS}/bDeviceClass
      importas -i CLASS 0
      exec ${virtualboxPkg}/libexec/virtualbox/VBoxCreateUSBNode.sh $MAJOR $MINOR $CLASS
    } {
      exec ${virtualboxPkg}/libexec/virtualbox/VBoxCreateUSBNode.sh --remove $MAJOR $MINOR
    }
  '';

in
{
  options.programs.virtualbox = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [virtualbox](${pkgs.virtualbox.meta.homepage}).

        ::: {.note}
        In order to pass USB devices from the host to guests, a user
        needs to be added to the `vboxusers` group.
        :::
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.virtualbox;
      defaultText = lib.literalExpression "pkgs.virtualbox";
      description = ''
        The package to use for `virtualbox`.
      '';
    };

    enableExtensionPack = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Install the Oracle VirtualBox Extension Pack (USB 2.0/3.0, RDP, ...).";
    };

    enableHardening = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Enable hardened VirtualBox, which ensures that only the binaries in the
        system path get access to the devices exposed by the kernel modules
        instead of all users in the vboxusers group.
      '';
    };

    vboxnet0 = {
      enable = lib.mkEnableOption "the VirtualBox vboxnet0 host-only network interface service";

      interface = lib.mkOption {
        type = lib.types.str;
        default = "vboxnet0";
        description = "Name of the VirtualBox host-only interface.";
      };
    };

  };

  config = lib.mkIf cfg.enable {
    boot.kernelModules = [
      "vboxdrv"
      "vboxnetadp"
      "vboxnetflt"
    ];

    boot.extraModulePackages = [ kernelModules ];

    environment.systemPackages = [ virtualboxPkg ];

    services.mdevd.hotplugRules = lib.mkMerge [
      # fallthrough rules at the top
      (lib.mkBefore ''
        -SUBSYSTEM=usb;DEVTYPE=usb_device;.* root:root 0600 +${devVBoxScript} add $MAJOR $MINOR /sys$DEVPATH
        -SUBSYSTEM=usb;DEVTYPE=usb_device;.* root:root 0600 -${devVBoxScript} remove $MAJOR $MINOR /sys$DEVPATH
      '')

      ''
        vboxdrv     root:vboxusers 0660
        vboxdrvu    root:root 0666
        vboxnetctl  root:vboxusers 0660
      ''
    ];

    services.udev.packages = [
      (pkgs.writeTextDir "/etc/udev/rules.d/virtualbox.rules" ''
        SUBSYSTEM=="usb_device", ACTION=="add", RUN+="${virtualboxPkg}/libexec/virtualbox/VBoxCreateUSBNode.sh $major $minor $attr{bDeviceClass}"
        SUBSYSTEM=="usb", ACTION=="add", ENV{DEVTYPE}=="usb_device", RUN+="${virtualboxPkg}/libexec/virtualbox/VBoxCreateUSBNode.sh $major $minor $attr{bDeviceClass}"
        SUBSYSTEM=="usb_device", ACTION=="remove", RUN+="${virtualboxPkg}/libexec/virtualbox/VBoxCreateUSBNode.sh --remove $major $minor"
        SUBSYSTEM=="usb", ACTION=="remove", ENV{DEVTYPE}=="usb_device", RUN+="${virtualboxPkg}/libexec/virtualbox/VBoxCreateUSBNode.sh --remove $major $minor"

        KERNEL=="vboxdrv",    OWNER="root", GROUP="vboxusers", MODE="0660", TAG+="systemd"
        KERNEL=="vboxdrvu",   OWNER="root", GROUP="root",      MODE="0666", TAG+="systemd"
        KERNEL=="vboxnetctl", OWNER="root", GROUP="vboxusers", MODE="0660", TAG+="systemd"
      '')
    ];

    users.groups = {
      vboxusers.gid = config.ids.gids.vboxusers;
    };

    security.wrappers =
      let
        mkSuid = program: {
          source = "${virtualboxPkg}/libexec/virtualbox/${program}";
          owner = "root";
          group = "vboxusers";
          setuid = true;
        };
        executables = [
          "VBoxHeadless"
          "VBoxNetAdpCtl"
          "VBoxNetDHCP"
          "VBoxNetNAT"
          "VBoxVolInfo"
          "VBoxSDL"
          "VirtualBoxVM"
        ];
      in
      lib.mkIf cfg.enableHardening (
        builtins.listToAttrs (map (x: { name = x; value = mkSuid x; }) executables)
      );

    dinit.services.vboxnet0 = lib.mkIf cfg.vboxnet0.enable {
      type = "scripted";
      command = pkgs.writeShellScript "vboxnet0" ''
        if [ ! -e /sys/class/net/${cfg.vboxnet0.interface} ]; then
          ${cfg.package}/bin/VBoxManage hostonlyif create || true
        fi
        i=0
        while [ ! -e /sys/class/net/${cfg.vboxnet0.interface} ] && [ "$i" -lt 60 ]; do
          i=$((i + 1))
          ${pkgs.coreutils}/bin/sleep 0.5
        done
        ${pkgs.iproute2}/bin/ip link set ${cfg.vboxnet0.interface} up 2>/dev/null || true
        ${pkgs.iproute2}/bin/ip link show ${cfg.vboxnet0.interface} >/dev/null 2>&1
      '';
      depends-on = [
        "rcboot"
        "udev-settle"
      ];
      restart = false;
    };
  };
}
