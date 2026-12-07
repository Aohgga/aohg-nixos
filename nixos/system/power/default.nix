# Legion 主机：system/power.nix
{
  config,
  pkgs,
  ...
}:
{
  services.power-profiles-daemon.enable = true;

  services.upower.enable = true;

  dinit.services.smartd = {
    type = "process";
    command = "${pkgs.smartmontools}/bin/smartd -n -q never";
    depends-on = [ "local-fs" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  dinit.services.power-profiles-daemon = {
    type = "process";
    command = "${pkgs.power-profiles-daemon}/libexec/power-profiles-daemon";
    depends-on = [ "dbusd" ];
    waits-for = [ "polkitd" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  dinit.services.upowerd = {
    type = "process";
    command = "${pkgs.upower}/libexec/upowerd";
    depends-on = [ "dbusd" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  # sched_ext BPF 调度器（NixOS 配置用的是 scx_bpfland）。

  environment.etc."scx_loader.toml".text = ''
    default_sched = "scx_bpfland"
  '';

  # scx_loader 是 D-Bus 服务：连不上 /run/dbus/system_bus_socket 时会永久
  # 退化成 monitor 模式，日志里只有
  # "Starting scx_loader monitor as standard process without dbus interface"，
  # default_sched 永远不会被加载（/sys/kernel/sched_ext/state 一直是 disabled）。
  # dbusd 的 depends-on 只保证进程 fork 了，不等 socket，所以在启动脚本里
  # 自己等 socket 出现。
  dinit.services.scx-loader = {
    type = "process";
    command = pkgs.writeShellScript "scx-loader-start" ''
      _i=0
      while [ "$_i" -lt 100 ]; do
        [ -S /run/dbus/system_bus_socket ] && break
        ${pkgs.coreutils}/bin/sleep 0.1
        _i=$((_i + 1))
      done
      exec ${pkgs.scx-loader}/bin/scx_loader -a
    '';
    depends-on = [ "dbusd" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  # 兜底：loader 起来了但 default_sched 没自动加载时，用 scxctl restore
  # 显式加载 scx_bpfland。反复重试到 loader 的 D-Bus 接口可用；失败也不
  # 影响启动。
  dinit.services.scx-sched = {
    type = "scripted";
    command = pkgs.writeShellScript "scx-sched-start" ''
      # 最多等 5 秒：这是 boot.d 里的服务，dinit 的 boot 会 waits-for 它，
      # 不能为了 scx 把启动拖太久。
      _i=0
      while [ "$_i" -lt 25 ]; do
        if ${pkgs.scx-loader}/bin/scxctl restore >/dev/null 2>&1; then
          exit 0
        fi
        ${pkgs.coreutils}/bin/sleep 0.2
        _i=$((_i + 1))
      done
      exit 0
    '';
    depends-on = [ "scx-loader" ];
    restart = false;
    "log-type" = "buffer";
  };

  # cronie 取代 systemd 定时器（nix GC 与每周 fstrim）。

  dinit.services.zram = {
    type = "scripted";
    command = pkgs.writeShellScript "zram-setup" ''
      ${pkgs.kmod}/bin/modprobe zram || exit 0
      mem=$(${pkgs.gawk}/bin/awk '/MemTotal/ {print $2}' /proc/meminfo)
      size=$((mem * 1024 * 50 / 100))
      echo lz4 > /sys/block/zram0/comp_algorithm 2>/dev/null || true
      echo "$size" > /sys/block/zram0/disksize
      ${pkgs.util-linux}/bin/mkswap /dev/zram0
      ${pkgs.util-linux}/bin/swapon /dev/zram0
    '';
    depends-on = [ "rcboot" ];
    restart = false;
    "log-type" = "buffer";
  };

  # NTP。这里没有 systemd-timesyncd，chrony 模块只接了一个 finit 服务，
  # 所以把 chronyd 当成普通 dinit 服务运行。rtcsync 会周期性写回 RTC；
  # makestep 用于校正启动时较大的时间偏差。
  # 不写 "allow"：这台机器不向网络提供时间服务。
}
