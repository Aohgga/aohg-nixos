# 启动清单（共享）：程序、服务和会话的 enable 只在这里，以及
# config/startup/{legion,mech,dsh,console-*}.nix 中声明。
# 模块只定义选项和实现，默认关闭，不替配置层决定启动什么。
# 由 config/default.nix 引入。
{ ... }:
{
  # dinit 本体与启动链
  dinit.enable = true;
  dinit.initrd.enable = true;
  dinit.turnstile.enable = true;

  # 基础系统服务
  services.udev.enable = true;
  services.dbus.enable = true;
  services.polkit.enable = true;
  services.elogind.enable = true;
  services.accounts-daemon.enable = true;
  services.udisks2.enable = true;
  services.gvfs.enable = true;
  services.nix-daemon.enable = true;
  services.agenix.enable = true;
  services.openssh.enable = true;
  services.networkmanager.enable = true;
  services.mihomo.enable = true;
  services.cron.enable = true;
  services.chrony.enable = true;
  services.dinit-health.enable = true;
  services.rtkit.enable = true;
  services.bluetooth.enable = true;
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;
  services.smartd.enable = true;
  services.scx-loader.enable = true;
  services.zram-swap.enable = true;
  services.greetd.enable = true;
  services.getty.enable = true;
  networking.firewall.enable = true;
  xdg.portal.enable = true;

  # 程序
  programs.resolvconf.enable = true;
  programs.sudo.enable = true;
  programs.gnome-keyring.enable = true;
  programs.fish.enable = true;
  programs.dconf.enable = true;
  programs.plymouth.enable = true;
  programs.pipewire.enable = true;
  programs.umbriel.enable = true;
  programs.noctalia.enable = true;

  # 本地功能
  aohg.desktop.input.enable = true;
  aohg.desktop.input.fcitx5.enable = true;
  aohg.desktop.input.sshAgent.enable = true;
  aohg.desktop.input.healthCheck.enable = true;
  aohg.home.enable = true;
  aohg.services.hwclock.enable = true;
}
