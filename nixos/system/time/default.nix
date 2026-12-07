# Legion 主机：system/time.nix
{
  lib,
  pkgs,
  ...
}:
{
  # 只读取一次 RTC，作为合并后的早期 oneshot（rcboot）的一部分。
  dinit.tasks.hwclock = {
    command = "${pkgs.util-linux}/bin/hwclock --hctosys";
  };
  dinit.taskGroups.rcboot = [ "hwclock" ];

  environment.etc."chrony.conf".text = ''
    pool 2.nixos.pool.ntp.org iburst
    makestep 1.0 3
    rtcsync
    driftfile /var/lib/chrony/drift
    dumpdir /var/lib/chrony
    leapsectz right/UTC
    clientloglimit 100000000
  '';

  # 50-udev-default.rules 把 /dev/rtc* 交给 "clock" 组；没有这个组时
  # 每次启动都会记录 "Failed to resolve group 'clock'"。

  dinit.services.chronyd = {
    type = "process";
    command = "${pkgs.chrony}/bin/chronyd -n -u chrony -f /etc/chrony.conf";
    depends-on = [
      "local-fs"
      "tmpfiles"
    ];
    waits-for = [ "NetworkManager" ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };

  # turnstile 也会为 greeter 打开用户会话；/var/empty 不可写，
  # greeter 的 dinit 实例就无法创建它的 boot.d，pam_turnstile
  # 便会阻塞/失败。给 greeter 一个可写的 home。
}
