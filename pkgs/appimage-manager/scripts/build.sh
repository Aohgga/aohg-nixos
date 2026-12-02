#!/usr/bin/env bash
# 构建 AppImage Manager（nix，带 noctalia 库）。
# 用法：scripts/build.sh [--check]
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)      # pkgs/appimage-manager
AOHG=$(cd "$ROOT/../.." && pwd)             # aohg-nixos 仓库根
REF=${NOCTALIA_REF:-/home/aohg/Documents/deepseek-harness/default-workspace/refs/noctalia}
SRC=/tmp/aim-build/noctalia-src

mkdir -p "$SRC"
rsync -a --delete "$REF/lib/" "$SRC/lib/"

cat > /tmp/aim-build/default.nix <<EOF
let
  inputs = import $AOHG/.tack { };
  pkgs = import inputs.nixpkgs { system = "x86_64-linux"; };
in
pkgs.callPackage $ROOT/nix/package.nix {
  noctaliaSrc = builtins.path { path = $SRC; name = "noctalia-lib-src"; };
}
EOF

CHECK_ARGS=()
if [[ "${1:-}" == "--check" ]]; then
  CHECK_ARGS+=(--check)
fi

nix-build "${CHECK_ARGS[@]}" /tmp/aim-build/default.nix -o /tmp/aim-result > /tmp/aim-build/last.log 2>&1 || {
  tail -40 /tmp/aim-build/last.log
  exit 1
}
grep -c "warning:" /tmp/aim-build/last.log || true
readlink -f /tmp/aim-result
