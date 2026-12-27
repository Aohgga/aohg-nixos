# TB321FU 设备服务：dinit 版本。用户态包和规则来自 tb321fu 输入。
{
  lib,
  pkgs,
  ...
}:
let
  haptics = pkgs.tb321fu-haptics;
  iioSensorProxy = pkgs.qcom-sns-iio-sensor-proxy;
  qcomSnsInit = pkgs.tb321fu-sns-init;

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

  brightnessLoad = pkgs.writeShellScript "tb321fu-brightness-load" ''
    set -eu
    export PATH=${lib.makeBinPath [ pkgs.coreutils ]}

    device=/sys/class/backlight/ktz8866-backlight
    state=/var/lib/tb321fu/brightness

    tries=0
    while [ "$tries" -lt 600 ] && [ ! -r "$device/brightness" ]; do
      sleep 0.1
      tries=$((tries + 1))
    done
    [ -r "$device/brightness" ] || exit 1

    max=$(cat "$device/max_brightness")
    if [ -s "$state" ]; then
      saved=$(cat "$state")
      if [ -n "$saved" ]; then
        case "$saved" in
          *[!0-9]*) ;;
          *)
            if [ "$saved" -ge 1 ] && [ "$saved" -le "$max" ]; then
              printf '%s\n' "$saved" > "$device/brightness"
            fi
            ;;
        esac
      fi
    else
      # First start: record the current brightness without changing it.
      current=$(cat "$device/brightness")
      if [ -n "$current" ]; then
        case "$current" in
          *[!0-9]*) ;;
          *)
            if [ "$current" -ge 1 ]; then
              mkdir -p "$(dirname "$state")"
              tmp="$state.tmp"
              printf '%s\n' "$current" > "$tmp"
              mv -f "$tmp" "$state"
            fi
            ;;
        esac
      fi
    fi
  '';

  brightnessSave = pkgs.writeShellScript "tb321fu-brightness-save" ''
    set -eu
    export PATH=${lib.makeBinPath [ pkgs.coreutils ]}

    device=/sys/class/backlight/ktz8866-backlight
    state=/var/lib/tb321fu/brightness

    [ -r "$device/brightness" ] || exit 0
    max=$(cat "$device/max_brightness")
    current=$(cat "$device/brightness" 2>/dev/null || true)
    if [ -n "$current" ]; then
      case "$current" in
        *[!0-9]*) ;;
        *)
          if [ "$current" -ge 1 ] && [ "$current" -le "$max" ]; then
            mkdir -p "$(dirname "$state")"
            tmp="$state.tmp"
            printf '%s\n' "$current" > "$tmp"
            mv -f "$tmp" "$state"
          fi
          ;;
      esac
    fi
  '';
in
{
  environment.systemPackages = [
    pkgs.qcom-sns-libssc
    pkgs.qcom-sns-hexagonrpc
    iioSensorProxy
    haptics
  ];

  hardware.firmware = [ haptics ];

  services.dbus.packages = [ iioSensorProxy ];
  services.udev.packages = [
    pkgs.tb321fu-sensor-data
    iioSensorProxy
    haptics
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
    command = "${qcomSnsInit}/bin/qcom-sns-init";
    depends-on = [
      "local-fs"
      "dbusd"
    ];
    restart = false;
  };

  dinit.services.iio-sensor-proxy = {
    type = "process";
    command = "${iioSensorProxy}/libexec/iio-sensor-proxy";
    depends-on = [
      "qcom-sns-init"
      "dbusd"
    ];
    restart = true;
  };

  dinit.services.tb321fu-brightness = {
    type = "scripted";
    command = brightnessLoad;
    stop-command = brightnessSave;
    depends-on = [ "local-fs" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  dinit.services.tb321fu-haptics = {
    type = "scripted";
    command = "${haptics}/libexec/tb321fu-haptics/bind-aw86937";
    depends-on = [ "local-fs" ];
    restart = false;
  };
}
