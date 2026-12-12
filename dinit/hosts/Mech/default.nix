# Mech 主机入口（dinit）：共享模块 + 主机模块 + home。
#
# 移植自 aohg-nixos 的 hosts/Mech：btrfs-wipe、impermanence 列表、lact、
# virtualbox 以及主机特定的 hardware/desktop/apps 模块。
{
  config,
  lib,
  pkgs,
  modules,
  agenixSecrets,
  ...
}:
{
  imports = [
    ../../nixos/default.nix
    ../../nixos/apps
    ./nixos/apps/helium.nix
    ./nixos/apps/splayer-next.nix
    ./nixos/apps/jellyfin-mpv-shim.nix
    ./nixos/apps/reims-ctl.nix
    ./nixos/apps/swayimg.nix
    ../../nixos/apps/System/virtualbox.nix
    modules.lact
    modules.virtualbox
    modules.flatpak

    ./packages
    ./nixos/system/boot.nix
    ./nixos/system/filesystem.nix
    ./nixos/hardware/graphics.nix
    ./nixos/hardware/audio.nix
    ./nixos/hardware/bluetooth.nix
    ./nixos/hardware/power.nix
    ./nixos/hardware/lact.nix
    ./nixos/hardware/virtualbox.nix
    ./nixos/hardware/reims-vgpu.nix
    ./nixos/desktop/fonts.nix
    ./nixos/desktop/greeter.nix
    ./nixos/desktop/umbriel-overrides.nix
  ];

  networking.hostName = "Mech";

  dinit.enable = true;
  dinit.logDir = "/var/log/dinit";
  dinit.userLogDir = "$HOME/.local/state/dinit";

  # 旧 systemd 配置里的两项主机特性，换到 dinit 后要显式打开：
  # - Intel 12 代需要微码更新；
  # - flatpak 服务提供 PAM PATH/XDG_DATA_DIRS、polkit 规则和 flatpak 用户组，
  #   只装 CLI 的话 flatpak 应用不会出现在 PATH/菜单里。
  hardware.cpu.intel.updateMicrocode = true;
  services.flatpak.enable = true;

  # Mech 的持久化 home 数据在 /persist-home/home/aohg（沿用旧 systemd
  # 配置），不是 Legion 的 /persistent/home/aohg。不显式设置时会用默认的
  # /persist-home，bind 源就成了 /persist-home/.config 这类空目录。
  aohg.persistence.home.root = "/persist-home/home/aohg";

  # 在 btrfs-wipe 之后保留。清单对齐旧 systemd 配置的实际 bind 目标
  # （home 侧用整目录覆盖，避免逐个登记漏项）。
  aohg.persistence.system.directories = [
    # dinit/本实现需要：machine-id、sshd 主机密钥、logrotate 状态。
    "/var/lib/dbus"
    "/var/lib/sshd"
    "/var/lib/logrotate"
    # Mech 专属
    "/etc/lact"
    "/var/lib/flatpak"
    # 日志持久化：/var/log 在 root 子卷里每次 wipe 会丢，bind 到 /persistent。
    "/var/log"
  ];
  # 用户数据目录（保留现有行为：这些目录必须在 wipe 后存活。
  # 应用配置按原配置逐个登记在各应用文件里）。
  aohg.persistence.home.directories = [
    ".local/share/flatpak"
    ".var/app"
    "Applications"
    "Archive"
    "Desktop"
    "Documents"
    "Downloads"
    "Games"
    "Music"
    "Pictures"
    "Projects"
    "Public"
    "Templates"
    "Videos"
    "VMs"
    "vm-space"
  ];

  # activation 里的 userborn 会读 /var/lib/nixos 的 uid/gid 映射和
  # /run/agenix/user-password，两者必须在 activation 之前就绪：
  # - dinit 的 agenix 服务跑在 activation 之后，来不及设密码；
  # - /var/lib/nixos 不 bind 的话 userborn 每次从空状态重新分配。
  # 顺带沿用旧 systemd 配置里 /persistent/etc/ssh 的 host key，避免
  # SSH 客户端 known_hosts 报变更。
  dinit.stage2PreActivation = ''
    mkdir -p /run/agenix
    _password_fallback=/persistent/secrets/user-password
    if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ]; then
      if ! ${pkgs.age}/bin/age -d -i /persistent/etc/ssh/ssh_host_ed25519_key \
        ${agenixSecrets}/user-password.age > /run/agenix/user-password; then
        cp "$_password_fallback" /run/agenix/user-password 2>/dev/null
      fi
    else
      cp "$_password_fallback" /run/agenix/user-password 2>/dev/null
    fi
    if [ -s /run/agenix/user-password ]; then
      chmod 0400 /run/agenix/user-password
    else
      echo "dinit-stage2: user-password 解密失败，且没有 $_password_fallback" > /dev/console
    fi

    mkdir -p /var/lib/nixos /persistent/var/lib/nixos
    mountpoint -q /var/lib/nixos || mount --bind /persistent/var/lib/nixos /var/lib/nixos

    if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ] && [ ! -s /var/lib/sshd/ssh_host_ed25519_key ]; then
      cp /persistent/etc/ssh/ssh_host_ed25519_key /var/lib/sshd/ssh_host_ed25519_key
      cp /persistent/etc/ssh/ssh_host_ed25519_key.pub /var/lib/sshd/ssh_host_ed25519_key.pub 2>/dev/null || true
      chmod 0600 /var/lib/sshd/ssh_host_ed25519_key
    fi
  '';
}
