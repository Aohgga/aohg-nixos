#!/usr/bin/env bash
# 构建 AppImage Manager（nix，带 noctalia 库）。
# 用法：scripts/build.sh [--check]
#   AIM_OUT_LINK=/path/to/result  把构建结果链接到该路径（默认 /tmp/aim-result）。
#                                 指向持久路径时它同时充当 gcroot，store 路径不会被 gc 掉。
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

RESULT_LINK=${AIM_OUT_LINK:-/tmp/aim-result}

nix-build "${CHECK_ARGS[@]}" /tmp/aim-build/default.nix -o "$RESULT_LINK" > /tmp/aim-build/last.log 2>&1 || {
  tail -40 /tmp/aim-build/last.log
  exit 1
}
grep -c "warning:" /tmp/aim-build/last.log || true
readlink -f "$RESULT_LINK"
