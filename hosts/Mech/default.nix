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
    "/etc/NetworkManager/system-connections"
    "/var/lib/NetworkManager"
    "/var/lib/AccountsService"
    "/var/lib/bluetooth"
    "/var/lib/udisks2"
    "/var/lib/upower"
    "/var/lib/power-profiles-daemon"
    "/var/lib/colord"
    "/var/lib/fwupd"
    "/var/lib/noctalia-greeter"
    "/var/lib/private/mihomo"
    # machine-id（/etc/machine-id 链到这里）；不持久化的话每次启动都换
    "/var/lib/dbus"
    "/var/log"
    "/var/lib/logrotate"
    # sshd 主机密钥（/var 每次启动重置）
    "/var/lib/sshd"
    # Mech 专属
    "/etc/lact"
    "/var/lib/flatpak"
  ];
  aohg.persistence.home.directories = [
    ".android"
    ".cache"
    ".cargo"
    ".config"
    ".dsh"
    ".local"
    ".rustup"
    ".ssh"
    ".steam"
    ".aspnet"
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
    if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ]; then
      if ! ${pkgs.age}/bin/age -d -i /persistent/etc/ssh/ssh_host_ed25519_key \
        ${agenixSecrets}/user-password.age > /run/agenix/user-password; then
        cp /persistent/secrets/user-password /run/agenix/user-password
      fi
    else
      cp /persistent/secrets/user-password /run/agenix/user-password
    fi
    chmod 0400 /run/agenix/user-password

    mkdir -p /var/lib/nixos /persistent/var/lib/nixos
    mountpoint -q /var/lib/nixos || mount --bind /persistent/var/lib/nixos /var/lib/nixos

    if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ] && [ ! -s /var/lib/sshd/ssh_host_ed25519_key ]; then
      cp /persistent/etc/ssh/ssh_host_ed25519_key /var/lib/sshd/ssh_host_ed25519_key
      cp /persistent/etc/ssh/ssh_host_ed25519_key.pub /var/lib/sshd/ssh_host_ed25519_key.pub 2>/dev/null || true
      chmod 0600 /var/lib/sshd/ssh_host_ed25519_key
    fi
  '';
}
