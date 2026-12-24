# Denial 的四个手机风格应用（dinit）。
#
# Camera 需要 Phonewave 的 braun 服务，Sensors 需要 steinerd 桥接；两者
# 都是 app 运行时依赖，在这里一并启动。
{ pkgs, ... }:
let
  braun = pkgs.braun;
  steinerdBridge = pkgs.steinerd-bridge;
in
{
  environment.systemPackages = [
    pkgs.denial-apps
    braun
  ];

  users.groups.braun = { };
  users.users.braun = {
    isSystemUser = true;
    group = "braun";
    extraGroups = [
      "video"
      "render"
    ];
    description = "Phonewave camera service";
  };

  services.dbus.packages = [
    braun
    steinerdBridge
  ];

  dinit.tmpfiles.rules = [
    "d /var/cache/braun 0700 braun braun -"
    "L+ /usr/share/braun - - - - ${braun}/share/braun"
  ];

  dinit.services.braun = {
    type = "process";
    command = pkgs.writeShellScript "braun-start" ''
      export XDG_CACHE_HOME=/var/cache/braun
      export VK_ICD_FILENAMES=${pkgs.mesa}/share/vulkan/icd.d/freedreno_icd.aarch64.json
      umask 0077
      exec ${pkgs.util-linux}/bin/setpriv \
        --reuid=braun --regid=braun --init-groups -- \
        ${braun}/bin/braun
    '';
    depends-on = [
      "tmpfiles"
      "local-fs"
      "dbusd"
    ];
    restart = "on-failure";
    "restart-delay" = 2;
    "stop-timeout" = 5;
    options = "no-new-privs";
    "log-type" = "buffer";
  };

  dinit.services.tb321fu-steinerd = {
    type = "process";
    command = pkgs.writeShellScript "tb321fu-steinerd-start" ''
      set -eu
      # 等 iio-sensor-proxy 真正拿到 system bus 名称后再连接。
      for _ in $(${pkgs.coreutils}/bin/seq 1 100); do
        if ${pkgs.dbus}/bin/dbus-send --system --print-reply \
          --dest=org.freedesktop.DBus /org/freedesktop/DBus \
          org.freedesktop.DBus.NameHasOwner string:net.hadess.SensorProxy 2>/dev/null \
          | ${pkgs.gnugrep}/bin/grep -q 'boolean true'; then
          break
        fi
        ${pkgs.coreutils}/bin/sleep 0.2
      done
      exec ${steinerdBridge}/bin/tb321fu-steinerd-bridge
    '';
    depends-on = [
      "dbusd"
      "iio-sensor-proxy"
    ];
    restart = true;
    "restart-delay" = 2;
    "log-type" = "buffer";
  };
}
