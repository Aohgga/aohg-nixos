#!/usr/bin/env bash
# Runtime sanity check for the Legion dinit system.
# Usage: scripts/check.sh        (no root needed except where noted)
# 故意不用 set -e：检查项失败后继续收集结果并在末尾汇总。
set -u
fail=0
ok()   { printf 'OK   %s\n' "$*"; }
bad()  { printf 'FAIL %s\n' "$*"; fail=1; }
warn() { printf 'WARN %s\n' "$*"; }

# 1. expected commands (system profile or per-user profile).
# No networkctl: that is a systemd-networkd tool and this system uses
# NetworkManager (nmcli).

# NVIDIA-only checks are not meaningful on the Adreno-based TB321FU.
has_nvidia=false
for vendor in /sys/bus/pci/devices/*/vendor; do
  if [ -r "$vendor" ] && [ "$(cat "$vendor" 2>/dev/null)" = "0x10de" ]; then
    has_nvidia=true
    break
  fi
done

expected=(
  noctalia noctalia-greeter-session umbriel
  kitty mpv fish yazi
  dinitctl dinit dinit-monitor nrs
  nmcli bluetoothctl
  ssh-add playerctl
)
if [ "$has_nvidia" = true ]; then
  expected+=(nvtop)
fi
for c in "${expected[@]}"; do
  if command -v "$c" >/dev/null 2>&1; then ok "command $c"; else
    # check the system profile explicitly (session PATH may differ)
    if ls /run/current-system/sw/bin/"$c" >/dev/null 2>&1; then ok "command $c (system profile)"; else bad "command $c missing"; fi
  fi
done

# 2. kernel cmdline / nvidia
if [ "$has_nvidia" = true ]; then
  grep -q 'nvidia-drm.modeset=1' /proc/cmdline && ok "cmdline nvidia-drm.modeset=1" || bad "cmdline lacks nvidia-drm.modeset=1"
  [ -r /sys/module/nvidia_drm/parameters/modeset ] && {
    m=$(cat /sys/module/nvidia_drm/parameters/modeset 2>/dev/null)
    [ "$m" = "Y" ] && ok "nvidia-drm modeset=Y" || warn "nvidia-drm modeset=$m (need sudo to read reliably)"
  }
fi

# 3. graphics environment
[ -e /run/opengl-driver ] && ok "/run/opengl-driver exists" || bad "/run/opengl-driver missing"
grep -q LD_LIBRARY_PATH /etc/security/pam_env.conf 2>/dev/null && ok "pam_env has LD_LIBRARY_PATH" || bad "pam_env lacks LD_LIBRARY_PATH"
grep -q LIBVA_DRIVER_NAME /etc/security/pam_env.conf 2>/dev/null && ok "pam_env has LIBVA_DRIVER_NAME" || warn "pam_env lacks LIBVA_DRIVER_NAME"

# 4. session services (run as the logged-in user)
if [ -n "${XDG_RUNTIME_DIR:-}" ]; then
  [ -S "$XDG_RUNTIME_DIR/bus" ] && ok "user dbus socket" || bad "user dbus socket missing"
  [ -S "$XDG_RUNTIME_DIR/gcr/ssh" ] && ok "gcr ssh-agent socket" || warn "gcr ssh-agent socket missing (ssh-agent failed?)"
fi

# 5. dinit health logs
[ -f /run/dinit-health.log ] && { grep -q FAIL /run/dinit-health.log && bad "dinit-health reported FAIL (see /run/dinit-health.log)" || ok "dinit-health log clean"; } || warn "no /run/dinit-health.log yet"

echo
[ "$fail" -eq 0 ] && echo "all critical checks passed" || echo "some checks failed"
exit "$fail"
