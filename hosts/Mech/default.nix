# Mech 主机入口（dinit）：共享模块 + 主机模块 + home。
#
# 移植自 aohg-nixos 的 hosts/Mech：btrfs-wipe、impermanence 列表、lact、
# virtualbox 以及主机特定的 hardware/desktop/apps 模块。
{
  config,
  lib,
  pkgs,
  modules,
  ...
}:
{
  dinit.enable = true;
  dinit.initrd.enable = true;
  dinit.turnstile.enable = true;
  services.dinit-health.enable = true;
  aohg.services.hwclock.enable = true;
  programs.plymouth.enable = true;
  programs.umbriel.dinit-health.enable = true;
  programs.noctalia.dinit-health.enable = true;

  imports = [
    ../../modules/default.nix
    ../../modules/services/dsh.nix
    ../../config/apps
    ../../config/apps/Network/helium.nix
    ../../config/apps/Video/splayer-next.nix
    ../../config/apps/Video/jellyfin-mpv-shim.nix

    ./hardware/boot-hardware.nix
    ./system/boot.nix
    ./system/filesystem-cron.nix
    ./hardware/graphics.nix
    ./hardware/audio.nix
    ./hardware/bluetooth.nix
    ./hardware/power.nix
    ./hardware/lact.nix
    ./hardware/virtualbox.nix
    ./hardware/reims-vgpu.nix
    ./system/persistence.nix
    ../../config/desktop/fonts.nix
    ./desktop/greeter.nix
    ./desktop/umbriel.nix
  ];

  networking.hostName = "Mech";

  # 旧 systemd 配置里的主机硬件特性，换到 dinit 后要显式打开：
  # - Intel 12 代需要微码更新。
  # flatpak 模块提供 PAM PATH/XDG_DATA_DIRS、
  # polkit 规则和 flatpak 用户组，只装 CLI 的话 flatpak 应用不会出现在 PATH/菜单里。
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
        ${config.aohg.secretsPath}/user-password.age > /run/agenix/user-password 2>/run/agenix/user-password.err; then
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
