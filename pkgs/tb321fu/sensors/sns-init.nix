{
  lib,
  coreutils,
  findutils,
  writeShellScriptBin,
  hexagonrpc,
  sensorData,
}:

writeShellScriptBin "qcom-sns-init" ''
  set -eu

  export PATH="${lib.makeBinPath [ coreutils findutils hexagonrpc ]}"

  HEXAGONRPCD="${hexagonrpc}/bin/hexagonrpcd"
  ROOT="${sensorData}/share/qcom/sm8650/Lenovo/tb321fu"
  PERSIST=/var/lib/qcom-sns/persist
  REGISTRY="$PERSIST/sensors/registry/registry"
  LOGDIR=/var/log/qcom-sns
  LOG="$LOGDIR/hexagonrpcd-init.log"

  mkdir -p "$REGISTRY" "$LOGDIR"

  pre_count=$(find "$REGISTRY" -type f 2>/dev/null | wc -l)
  if [ "$pre_count" -gt 0 ] && [ "$pre_count" -lt 200 ]; then
    echo "clearing partial registry_files=$pre_count before init" >>"$LOG"
    rm -rf "$PERSIST/sensors/registry"
    mkdir -p "$REGISTRY"
  fi

  waited=0
  while [ ! -e /dev/fastrpc-adsp ] && [ "$waited" -lt 60 ]; do
    sleep 1
    waited=$((waited + 1))
  done

  if [ ! -e /dev/fastrpc-adsp ]; then
    echo "missing /dev/fastrpc-adsp after $waited s" >>"$LOG"
    exit 1
  fi

  if [ ! -x "$HEXAGONRPCD" ]; then
    echo "missing executable $HEXAGONRPCD" >>"$LOG"
    exit 1
  fi

  if [ ! -d "$ROOT/sensors/registry" ] || [ ! -d "$ROOT/sensors/config" ]; then
    echo "missing TB321FU sensor data under $ROOT" >>"$LOG"
    exit 1
  fi

  tmp_log="$LOG.tmp"
  rm -f "$tmp_log"

  rc=0
  timeout 45 "$HEXAGONRPCD" \
    -f /dev/fastrpc-adsp \
    -d adsp \
    -s \
    -R "$ROOT" \
    >"$tmp_log" 2>&1 || rc=$?

  count=$(find "$REGISTRY" -type f 2>/dev/null | wc -l)

  if [ "$count" -lt 200 ]; then
    cat "$tmp_log" >>"$LOG"
    echo "registry_files=$count hexagonrpcd_rc=$rc" >>"$LOG"
    rm -f "$tmp_log"
    exit 1
  fi

  rm -f "$tmp_log"
  exit 0
''
