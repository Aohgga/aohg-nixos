# 启动确认与健康门槛回退（由 nrs 在安装新代时写入 boot-pending）。
{ pkgs, ... }:
let
  # Health-gated fallback for a freshly installed generation.  This is not
  # bootloader-level boot counting (which would also cover failures before
  # userspace); it only acts after the new system has booted far enough to run
  # services.  nrs writes /nix/var/nix/nrs/boot-pending before rebooting.
  bootConfirm = pkgs.writeShellScript "nrs-boot-confirm" ''
    set -u
    pending="''${NRS_PENDING:-/nix/var/nix/nrs/boot-pending}"
    delay="''${NRS_BOOT_CONFIRM_DELAY:-120}"
    current_system="''${NRS_CURRENT_SYSTEM:-/run/current-system}"
    health_cmd="''${NRS_HEALTH_CMD:-$current_system/sw/bin/dinit-health}"
    boot_log="''${NRS_BOOT_LOG:-/var/log/nrs-boot.log}"
    loader_conf="''${NRS_LOADER_CONF:-/boot/loader/loader.conf}"
    bootloader_conf="''${NRS_BOOTLOADER_CONF:-/etc/nrs/bootloader.conf}"
    ${pkgs.coreutils}/bin/mkdir -p "$(dirname "$boot_log")" 2>/dev/null || true
    if [ -r "$bootloader_conf" ]; then
      . "$bootloader_conf"
      loader_conf="''${loader_conf_path:-$loader_conf}"
    fi
    [ -r "$pending" ] || exit 0
    IFS='|' read -r pending_tl prev_entry < "$pending"
    current=$(${pkgs.coreutils}/bin/readlink -f "$current_system" 2>/dev/null || true)
    [ -n "$pending_tl" ] && [ "$pending_tl" = "$current" ] || exit 0
    ${pkgs.coreutils}/bin/sleep "$delay"
    if [ ! -x "$health_cmd" ]; then
      ${pkgs.coreutils}/bin/rm -f "$pending"
      echo "$(${pkgs.coreutils}/bin/date -Is) boot confirm skipped: dinit-health missing" >> "$boot_log"
      exit 0
    fi
    if "$health_cmd" >/dev/null 2>&1; then
      ${pkgs.coreutils}/bin/rm -f "$pending"
      echo "$(${pkgs.coreutils}/bin/date -Is) boot confirmed: $current" >> "$boot_log"
      exit 0
    fi
    if [ -n "$prev_entry" ] && [ -f "$loader_conf" ]; then
      if ${pkgs.gnugrep}/bin/grep -q '^default ' "$loader_conf"; then
        ${pkgs.gnused}/bin/sed -i "s|^default .*|default $prev_entry|" "$loader_conf"
      else
        printf 'default %s\n' "$prev_entry" >> "$loader_conf"
      fi
      echo "$(${pkgs.coreutils}/bin/date -Is) boot failed health; loader default reverted to $prev_entry" >> "$boot_log"
    else
      echo "$(${pkgs.coreutils}/bin/date -Is) boot failed health; no previous default recorded" >> "$boot_log"
    fi
    ${pkgs.coreutils}/bin/rm -f "$pending"
    exit 0
  '';
in
{
  system.build.nrsBootConfirm = bootConfirm;
  dinit.services.nrs-boot-confirm = {
    type = "process";
    command = "${bootConfirm}";
    depends-on = [ "local-fs" ];
    restart = false;
    "log-type" = "buffer";
  };
}
