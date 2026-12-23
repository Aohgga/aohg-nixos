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

  aohg.tmpfiles.rules = [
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
    restart = true;
    "restart-delay" = 2;
    "log-type" = "buffer";
  };

  dinit.services.tb321fu-steinerd = {
    type = "process";
    command = "${steinerdBridge}/bin/tb321fu-steinerd-bridge";
    depends-on = [
      "dbusd"
      "iio-sensor-proxy"
    ];
    restart = true;
    "restart-delay" = 2;
    "log-type" = "buffer";
  };
}
