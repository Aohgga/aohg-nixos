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

  dinit.services.scx-loader = {
    type = "process";
    command = "${pkgs.scx-loader}/bin/scx_loader -a";
    depends-on = [ "dbusd" ];
    restart = true;
    "restart-delay" = 1;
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
