# 共享：system/core.nix —— 只声明启用的服务，native 服务定义在框架模块里。
{ pkgs, ... }:
{
  services.dbus.enable = true;
  services.polkit.enable = true;
  services.elogind.enable = true;
  services.accounts-daemon.enable = true;
  services.udisks2.enable = true;
  services.gvfs.enable = true;

  # dsh-web 用 no-new-privs（对应 systemd 版的 NoNewPrivileges = true）：
  # dinit 的 no-new-privs 和 capabilities 支持需要开启构建选项。
  dinit.package = pkgs.dinit.overrideAttrs (old: {
    configureFlags = old.configureFlags ++ [ "--enable-capabilities" ];
    buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.libcap ];
  });

  # cgroup 资源限制（dinit 只把进程放进已经存在的 cgroup，由 stage 2 建树）。
  # 字段对应 systemd 的 MemoryMax/MemoryHigh/CPUQuota/CPUWeight/TasksMax/…
  dinit.cgroups = {
    "system/nix-daemon" = {
      memoryMax = "8G";
      memoryHigh = "6G";
      memorySwapMax = "0";
      cpuQuota = 800;
      cpuWeight = 50;
      pidsMax = 8192;
      oomGroup = true;
    };
    "system/sshd" = {
      memoryMax = "1G";
      pidsMax = 256;
    };
  };

  # 把守护进程放进自己的 cgroup；纯 dinit 服务选项，不改变服务本身。
  dinit.services.nix-daemon = {
    "run-in-cgroup" = "/system/nix-daemon";
    "oom-score-adj" = -500;
  };

  dinit.services.sshd = {
    "run-in-cgroup" = "/system/sshd";
    "rlimit-core" = 0;
  };
}
