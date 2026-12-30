# Droidloom（dinit）。
#
# 包里的 systemd 用户单元在这里改写为 dinit 用户服务；systemd socket
# 单元换成由各 broker 自己监听（它们的命令行支持未 socket 激活时的
# socket 路径参数）。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.droidloom;
  userName = config.aohg.user.name;
  userHome = config.aohg.user.home;
  groupName = config.aohg.user.group;
  package = pkgs.droidloom.override { inherit (cfg) gapps microg; };
  dinitctl = "${config.dinit.package}/bin/dinitctl";
  addonDir =
    if cfg.microg then "/usr/lib/droidloom/addons/microg" else "/usr/lib/droidloom/addons/gapps";

  # Droidloom 的自动 ADB 通过 `systemd-run --user` 启动用户 adb server。
  # dinit 没有 systemd-run；在 droidloomd 的 PATH 里放一个仅处理这次
  # 调用的替代品，直接把命令以 cell owner 身份执行。
  systemdRunShim = pkgs.writeShellScriptBin "systemd-run" ''
    set -eu
    saw_user=0
    while [ "$#" -gt 0 ]; do
      case "$1" in
        --user) saw_user=1; shift ;;
        --quiet|--collect|--no-block|--wait|--pty|--same-dir) shift ;;
        --service-type=*|--unit=*|--property=*|--description=*|--slice=*|--working-directory=*|--setenv=*|--uid=*|--gid=*|--nice=*|--on-active=*|--timer-property=*) shift ;;
        --service-type|--unit|--property|--description|--slice|--working-directory|--setenv|--uid|--gid|--nice)
          shift 2 ;;
        --) shift; break ;;
        -*) shift ;;
        *) break ;;
      esac
    done
    if [ "$saw_user" != 1 ] || [ "$#" -eq 0 ]; then
      exit 0
    fi
    case "$*" in
      *adb*) ;;
      *)
        echo "systemd-run shim: unsupported invocation: $*" >&2
        exit 1
        ;;
    esac
    if [ "$(${pkgs.coreutils}/bin/id -u)" = "${toString config.aohg.user.uid}" ]; then
      exec ${pkgs.coreutils}/bin/env \
        HOME=${lib.escapeShellArg userHome} USER=${userName} LOGNAME=${userName} \
        XDG_RUNTIME_DIR=/run/user/${toString config.aohg.user.uid} \
        PATH=/usr/bin:/bin:/run/current-system/sw/bin \
        "$@"
    fi
    exec ${pkgs.util-linux}/bin/setpriv \
      --reuid=${userName} --regid=${groupName} --init-groups \
      ${pkgs.coreutils}/bin/env \
        HOME=${lib.escapeShellArg userHome} USER=${userName} LOGNAME=${userName} \
        XDG_RUNTIME_DIR=/run/user/${toString config.aohg.user.uid} \
        PATH=/usr/bin:/bin:/run/current-system/sw/bin \
        "$@"
  '';

  densityScript = pkgs.writeShellScript "tb321fu-droidloom-density" ''
    set -eu
    dpi=195.5
    # start-umbriel 会把会话环境写进 dinit；Denial 的包装器写入 Denial。
    case "''${XDG_CURRENT_DESKTOP:-}" in
      *[Uu]mbriel*) dpi=150 ;;
      *) if ${dinitctl} --user --quiet is-started umbriel; then dpi=150; fi ;;
    esac
    file=${lib.escapeShellArg "${userHome}/.config/droidloom/density-v1.json"}
    ${pkgs.coreutils}/bin/mkdir -p "$(dirname "$file")"
    tmp="$file.tmp"
    if [ -f "$file" ] && ${pkgs.jq}/bin/jq -e 'type == "object"' "$file" >/dev/null 2>&1; then
      ${pkgs.jq}/bin/jq --argjson dpi "$dpi" '.dpiPerScale = $dpi' "$file" > "$tmp"
    else
      printf '{"dpiPerScale": %s}\n' "$dpi" > "$tmp"
    fi
    ${pkgs.coreutils}/bin/mv "$tmp" "$file"

    # 仅改 home 配置文件不一定更新已经在运行的 Android runtime；
    # 若 Droidloom 已启动，把当前会话密度同步到运行中的 cell。
    if ${dinitctl} --user --quiet is-started droidloom 2>/dev/null; then
      ${package}/bin/droidloomctl dpi "$dpi" >/dev/null 2>&1 || true
    fi
  '';

  envFileSnippet = file: ''
    if [ -r ${file} ]; then
      set -a
      . ${file}
      set +a
    fi
  '';

  pipewireDeps = lib.optionals (config.dinit.userServices ? pipewire) [
    "pipewire"
    "wireplumber"
    "pipewire-pulse"
  ];

  setupScript = pkgs.writeShellScript "droidloom-setup" ''
    set -eu
    export PATH=${lib.makeBinPath [ package pkgs.coreutils pkgs.jq ]}
    i=0
    while [ "$i" -lt 120 ]; do
      if [ -e /dev/dri/renderD128 ]; then
        break
      fi
      ${pkgs.coreutils}/bin/sleep 1
      i=$((i + 1))
    done
    uid="$(${pkgs.coreutils}/bin/id -u ${userName})"
    export PKEXEC_UID="$uid" SUDO_UID="$uid"
    "${package}/lib/droidloom/droidloom-package-helper" setup \
      --uid "$uid" --gpu auto
    ${lib.optionalString (cfg.gapps || cfg.microg) ''
      if [ -e "/var/lib/droidloom/users/$uid/data/data/.droidloom-gapps.json" ] \
        && ! ${pkgs.jq}/bin/jq -e '.gapps_dir | length > 0' \
          /etc/droidloom/cell.json >/dev/null 2>&1; then
        if ${pkgs.jq}/bin/jq --arg dir ${lib.escapeShellArg addonDir} \
          '.gapps_dir = $dir' /etc/droidloom/cell.json \
          > /etc/droidloom/cell.json.tmp; then
          ${pkgs.coreutils}/bin/mv /etc/droidloom/cell.json.tmp \
            /etc/droidloom/cell.json
        else
          ${pkgs.coreutils}/bin/rm -f /etc/droidloom/cell.json.tmp
        fi
      fi
    ''}
  '';

  waylandStart = pkgs.writeShellScript "droidloom-wayland-start" ''
    set -u
    export PATH=/run/current-system/sw/bin:$PATH
    export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
    ${envFileSnippet "/etc/droidloom/runtime.env"}
    ${envFileSnippet "$XDG_RUNTIME_DIR/droidloom/session.env"}
    export DROIDLOOM_MODE=desktop
    ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$XDG_RUNTIME_DIR/droidloom"
    # 开机早期 dinit 的 WAYLAND_DISPLAY 可能已被 start-umbriel 清空，
    # 直接使用当前会话的 Wayland socket，避免 droidloom-wayland 首次启动失败。
    if [ -z "''${WAYLAND_DISPLAY:-}" ] || [ ! -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; then
      WAYLAND_DISPLAY=
      i=0
      while [ "$i" -lt 100 ]; do
        for socket in "$XDG_RUNTIME_DIR"/wayland-*; do
          if [ -S "$socket" ]; then
            WAYLAND_DISPLAY="''${socket##*/}"
            break 2
          fi
        done
        ${pkgs.coreutils}/bin/sleep 0.1
        i=$((i + 1))
      done
      if [ -z "''${WAYLAND_DISPLAY:-}" ]; then
        echo "droidloom-wayland-start: no Wayland socket in $XDG_RUNTIME_DIR" >&2
        exit 1
      fi
    fi
    export WAYLAND_DISPLAY
    ${package}/bin/droidloom-wayland "$@" &
    wayland_pid=$!
    # 等 compositor 就绪；systemd 的 ExecStartPost 在 Type=notify 后运行。
    (
      ${pkgs.coreutils}/bin/sleep 2
      i=0
      while [ "$i" -lt 60 ]; do
        if ${package}/bin/droidloomctl start --cell >/dev/null 2>&1; then
          # Android 启动后应用当前会话密度；配置文件本身不会自动更新运行中的 cell。
          ${densityScript} >/dev/null 2>&1 || true
          exit 0
        fi
        ${pkgs.coreutils}/bin/sleep 1
        i=$((i + 1))
      done
    ) &
    starter_pid=$!
    stop() {
      ${package}/bin/droidloomctl stop --cell >/dev/null 2>&1 || true
      kill "$starter_pid" 2>/dev/null || true
      kill -TERM "$wayland_pid" 2>/dev/null || true
      wait "$wayland_pid" 2>/dev/null || true
    }
    trap 'stop; exit 143' HUP INT TERM
    set +e
    wait "$wayland_pid"
    status=$?
    ${package}/bin/droidloomctl stop --cell >/dev/null 2>&1 || true
    kill "$starter_pid" 2>/dev/null || true
    exit "$status"
  '';
in
{
  environment.systemPackages = [
    package
    pkgs.android-tools
    pkgs.e2fsprogs
    pkgs.iproute2
    pkgs.iptables
    pkgs.nftables
  ];
  # Droidloom 的网络命名空间通过 dlh1000 走主机转发；主机默认转发链是 drop。
  networking.firewall.extraForwardRules = ''
    iifname "dlh1000" accept
    oifname "dlh1000" ct state established,related accept
  '';
  services.udev.packages = [ package ];
  security.polkit.enable = true;
  services.pipewire.enable = lib.mkDefault true;
  # Droidloom 的 Android cell 会创建自己的 cpuset 子 cgroup。
  dinit.extraCgroupControllers = [ "cpuset" ];
  # cgroupSetup 只对 cfg.cgroups 中的路径启用祖先控制器；这里声明
  # supervisor 路径，让空的 cell 根 /system/droidloomd 也启用控制器。
  dinit.cgroups."system/droidloomd/supervisor" = { };

  # Droidloom 期望的 FHS 路径。
  dinit.tmpfiles.rules = [
    "d /usr/lib/systemd/user 0755 root root -"
    "L+ /usr/lib/systemd/user/droidloom.service - - - - ${package}/share/systemd/user/droidloom.service"
    "L+ /usr/share/droidloom - - - - ${package}/share/droidloom"
    "L+ /usr/bin/droidloom-applications - - - - ${package}/bin/droidloom-applications"
    "L+ /usr/bin/droidloom-supervisor - - - - ${package}/bin/droidloom-supervisor"
    "L+ /usr/bin/droidloom-wayland - - - - ${package}/bin/droidloom-wayland"
    "L+ /usr/bin/droidloomctl - - - - ${package}/bin/droidloomctl"
    "d /run/droidloom 0755 root root -"
  ];

  dinit.services.droidloom-mounts = {
    type = "scripted";
    command = pkgs.writeShellScript "droidloom-mounts" ''
      set -eu
      ${pkgs.coreutils}/bin/mkdir -p /usr/lib/droidloom
      marker=/run/droidloom-package-source
      # /usr/lib/droidloom 在持久化配置里是一个 bind mount；不能因为
      # mountpoint 已存在就跳过，必须把包里的 lib/droidloom 叠在上面。
      if [ "$(${pkgs.coreutils}/bin/cat "$marker" 2>/dev/null || true)" != "${package}/lib/droidloom" ]; then
        ${pkgs.util-linux}/bin/mount --bind ${package}/lib/droidloom /usr/lib/droidloom
        ${pkgs.util-linux}/bin/mount -o remount,bind,ro /usr/lib/droidloom
        printf '%s\n' ${package}/lib/droidloom > "$marker"
      fi
    '';
    depends-on = [
      "local-fs"
      "tmpfiles"
    ];
    restart = false;
    "log-type" = "buffer";
  };

  dinit.services.droidloomd = {
    type = "process";
    command = pkgs.writeShellScript "droidloomd-start" ''
      export PATH=${systemdRunShim}/bin:/run/current-system/sw/bin:$PATH
      "${package}/lib/droidloom/droidloom-package-helper" before-start || true
      exec ${package}/bin/droidloomd --supervisor /usr/bin/droidloom-supervisor
    '';
    depends-on = [
      "droidloom-mounts"
      "local-fs"
      "tmpfiles"
      "network.target"
    ];
    waits-for = [ "droidloom-setup" ];
    before = [ "greetd" ];
    # 与包里的 systemd 单元保持一致：cell 的 cgroup 根是
    # /system/droidloomd，droidloomd 自身放进空的 supervisor 子组，
    # 否则 cgroup v2 的 no-internal-process 规则会让 cell 无法创建
    # 子 cgroup（cpuset 等控制器因此报 EINVAL）。
    "run-in-cgroup" = "/system/droidloomd/supervisor";
    restart = true;
    "restart-delay" = 1;
    "stop-timeout" = 20;
    "log-type" = "buffer";
  };

  # Android 网络走 mihomo；只跳过 auto-redirect 的 TCP 重定向到本机 44641，
  # 否则 Droidloom 自己的 input 链会丢掉重定向流量。DNS 仍由 mihomo 劫持。
  dinit.services.droidloom-mihomo-network = {
    type = "process";
    command = pkgs.writeShellScript "droidloom-mihomo-network" ''
      set -u
      # 旧版本曾把 Droidloom 强制到 main 路由；清除规则，让它回到 mihomo TUN。
      ${pkgs.iproute2}/bin/ip rule del from 10.177.0.2 lookup main priority 100 2>/dev/null || true
      while :; do
        if ${pkgs.nftables}/bin/nft list chain inet mihomo prerouting >/dev/null 2>&1; then
          if ! ${pkgs.nftables}/bin/nft list chain inet mihomo prerouting 2>/dev/null \
            | ${pkgs.gnugrep}/bin/grep -qF 'iifname "dlh1000" meta l4proto tcp return'; then
            # 清理历史遗留的 Droidloom 规则，再插入当前的 TCP 绕过规则。
            for h in $(${pkgs.nftables}/bin/nft -a list chain inet mihomo prerouting \
              | ${pkgs.gawk}/bin/awk '/iifname "dlh1000"/ {print $NF}'); do
              ${pkgs.nftables}/bin/nft delete rule inet mihomo prerouting handle "$h" 2>/dev/null || true
            done
            ${pkgs.nftables}/bin/nft insert rule inet mihomo prerouting \
              iifname "dlh1000" meta l4proto tcp return 2>/dev/null || true
          fi
        fi
        ${pkgs.coreutils}/bin/sleep 5
      done
    '';
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  dinit.services.droidloom-setup = {
    type = "scripted";
    command = setupScript;
    depends-on = [
      "droidloom-mounts"
      "local-fs"
      "tmpfiles"
      "udev-settle"
    ];
    before = [ "greetd" ];
    restart = false;
    "log-type" = "buffer";
  };

  # 图形会话出现后（UMBRIEL 或 Denial），启动 Droidloom；Denial 会话没有
  # start-umbriel，所以 PipeWire 也在这里补上。
  dinit.userServices.droidloom-session-hook = {
    type = "process";
    command = pkgs.writeShellScript "droidloom-session-hook" ''
      set -u
      # /etc/dinit/user 对所有用户可见；greeter 等辅助用户的会话也会启动
      # 用户 dinit 实例，只在主用户的会话里启动这套服务。
      if [ "$(${pkgs.coreutils}/bin/id -un)" != "${userName}" ]; then
        exec ${pkgs.coreutils}/bin/sleep 2147483647
      fi
      dinitctl=${dinitctl}
      runtime="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
      start_once() {
        "$dinitctl" --user --quiet is-started "$1" 2>/dev/null ||
          "$dinitctl" --user --quiet start "$1" >/dev/null 2>&1 || true
      }
      density_session=""
      while true; do
        if "$dinitctl" --user --quiet is-started graphical.target 2>/dev/null; then
          # dbus-setenv 启动时会给 WAYLAND_DISPLAY 一个默认值 wayland-0，
          # 所以只看 graphical.target 会在纯 SSH 登录时误启动整套服务。
          wayland=0
          for socket in "$runtime"/wayland-*; do
            if [ -S "$socket" ]; then
              wayland=1
              break
            fi
          done
          if [ "$wayland" = 1 ]; then
            if "$dinitctl" --user --quiet is-started umbriel 2>/dev/null; then
              if [ "$density_session" != "umbriel" ]; then
                ${densityScript} >/dev/null 2>&1 || true
                density_session=umbriel
              fi
            else
              density_session=""
            fi
            if ! "$dinitctl" --user --quiet is-started umbriel 2>/dev/null; then
              for svc in pipewire wireplumber pipewire-pulse fcitx5; do
                start_once "$svc"
              done
            fi
            if [ -e /etc/droidloom/cell.json ]; then
              for svc in droidloom droidloom-applications droidloom-recovery; do
                start_once "$svc"
              done
            fi
          fi
        fi
        ${pkgs.coreutils}/bin/sleep 2
      done
    '';
    depends-on = [ "login.target" ];
    boot = true;
    restart = true;
    "restart-delay" = 2;
    "log-type" = "buffer";
  };

  dinit.userServices.tb321fu-droidloom-density = {
    type = "scripted";
    command = densityScript;
    depends-on = [ "graphical.target" ];
    boot = false;
    restart = false;
    "log-type" = "buffer";
  };

  dinit.userServices.droidloom-audio = {
    type = "process";
    command = pkgs.writeShellScript "droidloom-audio-start" ''
      set -eu
      export PATH=/run/current-system/sw/bin:$PATH
      export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
      if [ -r "$HOME/.config/droidloom/audio.env" ]; then
        set -a
        . "$HOME/.config/droidloom/audio.env"
        set +a
      fi
      ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$XDG_RUNTIME_DIR/droidloom"
      ${pkgs.coreutils}/bin/rm -f \
        "$XDG_RUNTIME_DIR/droidloom/audio.sock" \
        "$XDG_RUNTIME_DIR/droidloom/volume.sock"
      exec ${package}/bin/droidloom-audio \
        --socket "$XDG_RUNTIME_DIR/droidloom/audio.sock" \
        --volume-socket "$XDG_RUNTIME_DIR/droidloom/volume.sock"
    '';
    depends-on = [ "graphical.target" ] ++ pipewireDeps;
    boot = false;
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  dinit.userServices.droidloom-devices = {
    type = "process";
    command = pkgs.writeShellScript "droidloom-devices-start" ''
      set -eu
      export PATH=/run/current-system/sw/bin:$PATH
      export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
      ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$XDG_RUNTIME_DIR/droidloom"
      ${pkgs.coreutils}/bin/rm -f \
        "$XDG_RUNTIME_DIR/droidloom/haptics.sock" \
        "$XDG_RUNTIME_DIR/droidloom/camera.sock" \
        "$XDG_RUNTIME_DIR/droidloom/fingerprint.sock" \
        "$XDG_RUNTIME_DIR/droidloom/credential.sock" \
        "$XDG_RUNTIME_DIR/droidloom/location.sock" \
        "$XDG_RUNTIME_DIR/droidloom/brightness.sock"
      exec ${package}/bin/droidloom-devices \
        --haptics-socket "$XDG_RUNTIME_DIR/droidloom/haptics.sock" \
        --camera-socket "$XDG_RUNTIME_DIR/droidloom/camera.sock" \
        --fingerprint-socket "$XDG_RUNTIME_DIR/droidloom/fingerprint.sock" \
        --credential-socket "$XDG_RUNTIME_DIR/droidloom/credential.sock" \
        --location-socket "$XDG_RUNTIME_DIR/droidloom/location.sock" \
        --brightness-socket "$XDG_RUNTIME_DIR/droidloom/brightness.sock"
    '';
    depends-on = [
      "graphical.target"
      "dbus"
    ];
    boot = false;
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  dinit.userServices.droidloom-gpu = {
    type = "process";
    command = pkgs.writeShellScript "droidloom-gpu-start" ''
      set -eu
      export PATH=/run/current-system/sw/bin:$PATH
      export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
      ${envFileSnippet "/etc/droidloom/runtime.env"}
      ${envFileSnippet "/usr/lib/environment.d/60-droidloom.conf"}
      ${pkgs.coreutils}/bin/rm -f "$XDG_RUNTIME_DIR/droidloom/gpu.sock"
      # GPU 转发只在 setup 明确选择时启用；Mesa 原生渲染不启动 GPU server。
      if [ -z "''${DROIDLOOM_GPU:-}" ]; then
        echo "droidloom-gpu: GPU forwarding is not configured; not starting" >&2
        exit 0
      fi
      ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$XDG_RUNTIME_DIR/droidloom"
      exec ${package}/bin/droidloom-gpu-server \
        --socket "$XDG_RUNTIME_DIR/droidloom/gpu.sock"
    '';
    depends-on = [ "graphical.target" ];
    boot = false;
    restart = "on-failure";
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  dinit.userServices.droidloom = {
    type = "process";
    command = waylandStart;
    depends-on = [
      "graphical.target"
      "tb321fu-droidloom-density"
      "droidloom-audio"
      "droidloom-devices"
    ];
    boot = false;
    restart = true;
    "restart-delay" = 1;
    "stop-timeout" = 150;
    "log-type" = "buffer";
  };

  dinit.userServices.droidloom-applications = {
    type = "process";
    command = pkgs.writeShellScript "droidloom-applications-start" ''
      set -eu
      [ -e /etc/droidloom/cell.json ] || exit 0
      export PATH=/run/current-system/sw/bin:$PATH
      export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
      exec ${package}/bin/droidloom-applications
    '';
    depends-on = [ "droidloom" ];
    boot = false;
    restart = true;
    "restart-delay" = 2;
    "log-type" = "buffer";
  };

  dinit.userServices.droidloom-recovery = {
    type = "process";
    command = pkgs.writeShellScript "droidloom-recovery-start" ''
      set -eu
      [ -e /etc/droidloom/cell.json ] || exit 0
      export PATH=/run/current-system/sw/bin:$PATH
      export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
      exec ${package}/bin/droidloomctl supervise --cell
    '';
    depends-on = [ "droidloom" ];
    boot = false;
    restart = true;
    "restart-delay" = 5;
    "stop-timeout" = 10;
    "log-type" = "buffer";
  };
}
