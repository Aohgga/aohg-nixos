# TB321FU 设备服务：dinit 版本。用户态包和规则来自 tb321fu 输入。
{
  lib,
  pkgs,
  tb321fuSrc,
  ...
}:
let
  sensors = import "${tb321fuSrc}/modules/hardware/tb321fu-sensors-package" { inherit pkgs; };
  haptics = import "${tb321fuSrc}/modules/hardware/tb321fu-haptics-package" { inherit pkgs; };
  sensorRules = pkgs.writeTextDir "lib/udev/rules.d/80-tb321fu-sensors.rules" (
    builtins.readFile "${tb321fuSrc}/resources/hardware/udev/80-tb321fu-sensors.rules"
  );

  markBootSuccessful = pkgs.writeShellScript "tb321fu-mark-boot-successful" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.util-linux
        pkgs.gptfdisk
        pkgs.gnused
      ]
    }
    for p in boot_a boot_b; do
      dev=$(readlink -f /dev/disk/by-partlabel/$p) || continue
      disk=/dev/$(lsblk -no PKNAME "$dev")
      n=$(cat /sys/class/block/''${dev##*/}/partition)
      attr=$(sgdisk -i "$n" "$disk" | sed -n "s/^Attribute flags: //p")
      [ -n "$attr" ] || continue
      if [ $(( (0x$attr >> 50) & 1 )) = 1 ]; then
        [ $(( (0x$attr >> 54) & 1 )) = 1 ] && exit 0
        echo "marking $p successful"
        exec sgdisk -A "$n:set:54" "$disk"
      fi
    done
    echo "no active boot slot found" >&2
    exit 1
  '';
in
{
  environment.systemPackages = [
    sensors
    haptics
  ];

  services.dbus.packages = [ sensors ];
  services.udev.packages = [
    sensors
    haptics
    sensorRules
  ];

  dinit.services.tb321fu-gpu-devfreq = {
    type = "scripted";
    command = pkgs.writeShellScript "tb321fu-gpu-devfreq" ''
      _i=0
      while [ "$_i" -lt 100 ] && [ ! -e /sys/class/devfreq/3d00000.gpu/governor ]; do
        ${pkgs.coreutils}/bin/sleep 0.1
        _i=$((_i + 1))
      done
      for f in /sys/class/devfreq/3d00000.gpu/*; do
        if [ -f "$f" ]; then ${pkgs.coreutils}/bin/chmod a+w "$f"; fi
      done
      if [ -e /sys/class/devfreq/3d00000.gpu/governor ]; then
        echo performance > /sys/class/devfreq/3d00000.gpu/governor
      fi
    '';
    depends-on = [
      "local-fs"
      "udev-settle"
    ];
    restart = false;
  };

  dinit.services.tb321fu-mark-boot-successful = {
    type = "scripted";
    command = "${markBootSuccessful}";
    depends-on = [ "local-fs" ];
    restart = false;
  };

  dinit.services.qcom-sns-init = {
    type = "scripted";
    command = "${sensors}/libexec/qcom-sns/qcom-sns-init";
    depends-on = [
      "local-fs"
      "dbusd"
    ];
    restart = false;
  };

  dinit.services.iio-sensor-proxy = {
    type = "process";
    command = "${sensors}/libexec/iio-sensor-proxy";
    depends-on = [
      "qcom-sns-init"
      "dbusd"
    ];
    restart = true;
  };

  dinit.services.tb321fu-haptics = {
    type = "scripted";
    command = "${haptics}/libexec/tb321fu-haptics/bind-aw86937";
    depends-on = [ "local-fs" ];
    restart = false;
  };
}
