#!/usr/bin/env bash
# 为最近的 N 个 NixOS generation 分别生成 UKI，放进 ESP 的 /EFI/Linux/，
# systemd-boot 会自动为每个 UKI 显示一个菜单项（名字带 generation）。
# classic 启动项保留，作为回退。
#
# 用法：
#   cd systemd && bash scripts/install-uki.sh
#   NUKI_KEEP=3 bash scripts/install-uki.sh   # 只保留最近 3 代
#   DRY_RUN=1 bash scripts/install-uki.sh     # 生成到 /tmp/uki-dry，不写 ESP
set -euo pipefail

keep=${NUKI_KEEP:-5}

ukify=${UKIFY:-}
if [ -z "$ukify" ]; then
  if [ -x /run/current-system/sw/lib/systemd/ukify ]; then
    ukify=/run/current-system/sw/lib/systemd/ukify
  else
    # systemd 的 out 输出通常不带 ukify，store 里的 systemdUkify 包才有。
    # 用 glob 只匹配 store 顶层目录，比 find 快。
    ukify=$(ls -d /nix/store/*-systemd-*/lib/systemd/ukify 2>/dev/null | sort -V | tail -1)
  fi
fi
[ -x "$ukify" ] || { echo "找不到 ukify（设置 UKIFY=/path/to/ukify）" >&2; exit 1; }

outdir=/boot/EFI/Linux
if [ "${DRY_RUN:-0}" = 1 ]; then
  outdir=/tmp/uki-dry
  rm -rf "$outdir"
fi
mkdir -p "$outdir"

gens=$(find /nix/var/nix/profiles -maxdepth 1 -name 'system-*-link' -printf '%f\n' 2>/dev/null |
  sed -E 's/^system-([0-9]+)-link$/\1/' | sort -n | tail -n "$keep")
[ -n "$gens" ] || { echo "没有 generation" >&2; exit 1; }

if [ "${DRY_RUN:-0}" != 1 ]; then
  sudo mount -o remount,rw /boot 2>/dev/null || true
  sudo mkdir -p "$outdir"
fi

keep_list=""
for gen in $gens; do
  link="/nix/var/nix/profiles/system-$gen-link"
  boot="$link/boot.json"
  [ -f "$boot" ] || { echo "跳过 generation $gen：没有 boot.json"; continue; }
  kernel=$(jq -r '.["org.nixos.bootspec.v1"].kernel' "$boot")
  initrd=$(jq -r '.["org.nixos.bootspec.v1"].initrd' "$boot")
  init=$(jq -r '.["org.nixos.bootspec.v1"].init' "$boot")
  params=$(jq -r '.["org.nixos.bootspec.v1"].kernelParams | join(" ")' "$boot")
  rel=$(mktemp)
  out=$(mktemp --suffix=.efi)
  printf 'NAME="NixOS"\nPRETTY_NAME="NixOS (Generation %s)"\nID=nixos\nVERSION="generation %s"\n' "$gen" "$gen" >"$rel"
  echo "== generation $gen"
  "$ukify" build --linux "$kernel" --initrd "$initrd" \
    --cmdline "$init $params" --os-release "@$rel" --output "$out" >/dev/null
  target="$outdir/nixos-generation-$gen.efi"
  if [ "${DRY_RUN:-0}" = 1 ]; then
    mv "$out" "$target"
  else
    sudo install -m 0644 "$out" "$target"
  fi
  keep_list="$keep_list $gen"
  rm -f "$out" "$rel"
done

# 清理不再保留的代际
for f in "$outdir"/nixos-generation-*.efi; do
  [ -e "$f" ] || continue
  g=${f##*/nixos-generation-}
  g=${g%.efi}
  case " $keep_list " in
    *" $g "*) ;;
    *)
      echo "清理 $f"
      if [ "${DRY_RUN:-0}" = 1 ]; then rm -f "$f"; else sudo rm -f "$f"; fi
      ;;
  esac
done

echo "完成：$outdir 下有 $(ls "$outdir"/nixos-generation-*.efi 2>/dev/null | wc -l) 个 UKI"
