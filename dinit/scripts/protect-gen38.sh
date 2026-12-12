#!/usr/bin/env bash
# 把 nrs 的指定 generation 固定成一个独立、不会被 nrs prune 删除、
# 也不会被 nix-collect-garbage 回收的启动项。
#
# 用法：sudo ./scripts/protect-gen38.sh [generation]（默认 38）
# 之后 loader 默认项会指向 dinit-gen<generation>-safe.conf；即使以后又 nrs boot
# 了新系统、默认项被 nrs 改掉，这个安全项仍会留在 systemd-boot 菜单里。
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "请用 sudo 运行：sudo $0" >&2
  exit 1
fi

GEN="${1:-38}"
HIST=/nix/var/nix/nrs/history

TOP=$(awk -F'|' -v g="$GEN" '$2 == g { print $3 }' "$HIST" | tail -n1)
BOOTFILES=$(awk -F'|' -v g="$GEN" '$2 == g { print $4 }' "$HIST" | tail -n1)

if [ -z "$TOP" ] || [ ! -e "$TOP" ]; then
  echo "找不到 generation $GEN 的 toplevel（$HIST）" >&2
  exit 1
fi
if [ -z "$BOOTFILES" ] || [ ! -f "$BOOTFILES/dinit/uki.efi" ]; then
  echo "找不到 generation $GEN 的 uki.efi（$BOOTFILES）" >&2
  exit 1
fi

SAFE_DIR=/boot/dinit/gen${GEN}-safe
SAFE_UKI=$SAFE_DIR/uki.efi
ENTRY=/boot/loader/entries/dinit-gen${GEN}-safe.conf
LOADER=/boot/loader/loader.conf

install -d -m 0755 "$SAFE_DIR"
cp -f "$BOOTFILES/dinit/uki.efi" "$SAFE_UKI"
chmod 0644 "$SAFE_UKI"

install -d -m 0755 /boot/loader/entries
{
  echo "title NixOS (dinit gen${GEN} protected, UKI)"
  echo "efi /dinit/gen${GEN}-safe/uki.efi"
  echo "sort-key nixos-dinit-gen${GEN}-safe"
  if [ -s /etc/machine-id ]; then
    echo "machine-id $(cat /etc/machine-id)"
  fi
} >"$ENTRY"
chmod 0644 "$ENTRY"

# GC root：nix-collect-garbage / nrs gc 不会删掉这两条 store path。
install -d -m 0755 /nix/var/nix/gcroots
ln -sfn "$TOP" /nix/var/nix/gcroots/gen${GEN}-toplevel
ln -sfn "$BOOTFILES" /nix/var/nix/gcroots/gen${GEN}-bootfiles

# 暂时把默认项指到该 generation；以后 nrs boot 会改回新代，安全项仍在菜单里。
install -d -m 0755 /boot/loader
touch "$LOADER"
sed -i '/^default[[:space:]]/d' "$LOADER"
echo "default dinit-gen${GEN}-safe.conf" >>"$LOADER"
if ! grep -q '^timeout[[:space:]]' "$LOADER"; then
  echo 'timeout 5' >>"$LOADER"
fi

sync

echo "已创建："
echo "  启动项  $ENTRY"
echo "  UKI     $SAFE_UKI"
echo "  GC root /nix/var/nix/gcroots/gen${GEN}-toplevel -> $TOP"
echo "  GC root /nix/var/nix/gcroots/gen${GEN}-bootfiles -> $BOOTFILES"
echo "  loader 默认项 -> dinit-gen${GEN}-safe.conf"
echo
echo "以后 nrs boot 新系统时 default 可能被 nrs 改掉，但 dinit-gen${GEN}-safe"
echo "这一项不会被 prune；重启时从 systemd-boot 菜单里选它即可。"
