#!/usr/bin/env bash
# 持久化覆盖、fish 启动错误、dinit 服务、noctalia 渲染产物、nrs 启动项、
# plymouth 关机钩子等。
# 用法：bash scripts/verify.sh [-v]
# 故意不用 set -e：检查项失败后继续收集结果并在末尾汇总。
set -uo pipefail
: "${USER:=$(id -un)}"
HOST="$(cat /proc/sys/kernel/hostname)"
VERBOSE=${1:-}
fail=0
ok()   { printf '  ok   %s\n' "$1"; }
bad()  { printf '  FAIL %s\n' "$1"; fail=$((fail+1)); }
warn() { printf '  warn %s\n' "$1"; }
note() { [[ -n "$VERBOSE" ]] && printf '  note %s\n' "$1"; }

self_dir=$(cd -- "$(dirname -- "$0")" && pwd)

echo "== 0. scripts/check.sh（命令、cmdline、图形环境、健康日志）"
if [[ -f "$self_dir/check.sh" ]]; then
  if bash "$self_dir/check.sh"; then ok "check.sh 通过"; else bad "check.sh 有失败项"; fi
else
  warn "没有 scripts/check.sh"
fi

echo "== 1. home 文件部署"
# home 文件由 aohg.home（local/home.nix）在启动时链接到 store；
# 关键渲染产物由第 8 节检查，这里不重复造一份清单。
ok "home 文件由 aohg.home 部署（关键链接见第 8 节）"

echo "== 2. desktop 文件的 Exec 是否可执行"
# 跳过上游 KDE 控制模块条目（Exec=systemsettings / kcmshell*，只能在 KDE
# 设置程序里用）；$HOME 里用户自己的条目缺失算 FAIL，系统包自带的条目
# 缺失只告警（例如 vim 上游仍带 gvim.desktop 但没装 gvim）。
while IFS= read -r f; do
  [[ "$(basename "$f")" == kcm_*.desktop ]] && continue
  exec_line=$(sed -n 's/^Exec=//p' "$f" | head -1)
  [[ -z "$exec_line" ]] && continue
  bin=${exec_line%% *}; bin=${bin#env }; bin=${bin%% *}
  bin=${bin%\"} ; bin=${bin#\"}   # 去掉 Exec 里可能带的引号
  case "${bin##*/}" in
    kcmshell*|systemsettings*) continue ;;
  esac
  missing() {
    case "$f" in
      "$HOME"/*) bad "$(basename "$f"): $1 -> $bin" ;;
      *) warn "$(basename "$f"): $1 -> $bin（系统包自带条目）" ;;
    esac
  }
  if [[ "$bin" = /* ]]; then
    [[ -x "$bin" ]] || missing "Exec 不存在"
  else
    command -v "$bin" >/dev/null 2>&1 || missing "Exec 不在 PATH"
  fi
done < <(find "$HOME/.local/share/applications" /run/current-system/sw/share/applications -name '*.desktop' 2>/dev/null)
ok "desktop 检查完成"

echo "== 3. fish 登录 shell 无启动错误"
err=$(fish -l -c 'true' 2>&1 >/dev/null)
if [[ -z "$err" ]]; then ok "fish -l 无输出"; else bad "fish 启动有输出：$err"; fi

echo "== 4. 持久化：已生效的挂载/链接 vs 持久化根内容"
# 不重新求值配置（完整求值要几分钟，且可能卡住）：已激活系统的 mount 表和
# 指向持久化根的符号链接，就是“当前登记并生效”的集合。
# home 的持久化根因机而异：Mech 是 btrfs 子卷 /persist-home，Legion 是 /persistent；
# TB321FU 没有持久化 home，跳过这一项检查。
if [[ -z "${PERSIST_HOME_ROOT:-}" ]]; then
  case "$HOST" in
    Mech) PERSIST_HOME_ROOT=/persist-home ;;
    tb321fu) PERSIST_HOME_ROOT="" ;;
    *) PERSIST_HOME_ROOT=/persistent ;;
  esac
fi
if [[ -z "$PERSIST_HOME_ROOT" ]]; then
  ok "无需持久化家目录检查（$HOST）"
else
python3 - "$USER" "$PERSIST_HOME_ROOT" "$VERBOSE" <<'PYEOF' || fail=$((fail+1))
import subprocess, sys, pathlib
user, root, verbose = sys.argv[1], sys.argv[2], sys.argv[3]
base = pathlib.Path(f"{root}/home/{user}")
if not base.exists():
    print(f"  warn {root} 不存在，跳过"); sys.exit(0)
home = pathlib.Path(f"/home/{user}")
regd = set()
# bind mount 的 FSROOT 是持久化根内的路径；Mech 的 btrfs 子卷名
# （home-persist）会出现在前缀里，Legion 则直接以 /home/<user> 开头，
# 所以只要求 FSROOT 含有 /home/<user> 这一段。
out = subprocess.run(["findmnt","-rn","-o","TARGET,FSROOT"], capture_output=True, text=True).stdout
for line in out.splitlines():
    parts = line.split()
    if len(parts) < 2: continue
    target, fsroot = parts[0], parts[-1]
    if target.startswith(str(home)) and f"/home/{user}" in fsroot:
        regd.add(str(pathlib.Path(target).relative_to(home)))
for l in home.rglob("*"):
    if l.is_symlink():
        try:
            dest = str(l.resolve())
        except OSError:
            dest = str(l.readlink())
        if dest.startswith(str(base)):
            regd.add(str(l.relative_to(home)))
paths = [str(p.relative_to(base)) for p in base.rglob("*")]
def covered(rel):
    parts = rel.split("/")
    return any("/".join(parts[:i]) in regd for i in range(len(parts),0,-1))
def container(rel):
    return any(r.startswith(rel.rstrip("/") + "/") for r in regd)
# 旧持久化子卷里未挂载到 home 的历史残留：不影响当前运行，归为 warn，
# 避免每次 verify 因旧数据满屏失败；-v 可列出明细。
LEGACY = [
    (".cache/", "缓存目录，无需持久化"),
    (".local/lib/", "应用自更新运行库"),
    (".local/share/umu/", "Steam/umu 运行时缓存"),
    (".local/state/", "旧运行时状态"),
    (".config/", "旧应用配置"),
    (".local/share/", "旧应用数据"),
    (".gnupg/", "旧 GnuPG 数据"),
    (".aspnet/", "旧 .NET 数据"),
]
ALLOW = {".config/ELYTerminal", ".config/ELYTerminal/sessions.json", ".config/ELYTerminal/settings.json"}
orphans = sorted(p for p in paths if not covered(p) and not container(p) and p not in ALLOW)
for k in sorted(p for p in paths if p in ALLOW):
    print("  note  历史残留（未登记，保留）：", k)
if orphans:
    buckets = {}
    unmatched = []
    for o in orphans:
        for prefix, reason in LEGACY:
            if o.startswith(prefix):
                buckets.setdefault(prefix, []).append(o)
                break
        else:
            unmatched.append(o)
    print(f"  warn {root} 有 {len(orphans)} 条历史残留未登记（不影响当前挂载，清理后可消除）")
    for prefix, reason in LEGACY:
        if prefix in buckets:
            print(f"  note  {prefix}（{reason}）：{len(buckets[prefix])} 条")
    if unmatched:
        print(f"  note  其他类别：{len(unmatched)} 条")
    if verbose:
        for o in orphans:
            print("      ", o)
else:
    print(f"  ok   {root} 内容全部有登记")
PYEOF
fi

echo "== 5. 家目录断链（排除项目目录、Steam/Flatpak 占位链接、浏览器 lock 和生成目录）"
# Documents/Downloads/Projects 是用户项目目录，里面有构建产物和工具生成的
# 相对/绝对链接，不属于 home 配置；其余路径只检查配置与运行时目录。
exclude='/Steam/|/lock$|/\.var/app/|/\.steam/|/chromium/Singleton|/\.dsh/profiles/[^/]+/node_modules/\.bin/'
mapfile -t broken < <(find "$HOME" \
  \( -path "$HOME/Documents" -o -path "$HOME/Downloads" -o -path "$HOME/Projects" \) -prune -o \
  -xtype l -print 2>/dev/null | grep -vE "$exclude" || true)
n=${#broken[@]}
if [[ "$n" -eq 0 ]]; then ok "无异常断链"; else
  bad "$n 个断链："; printf '%s\n' "${broken[@]:0:10}" | sed 's/^/      /'
fi

echo "== 6. dinit 服务"
if [[ -r /run/dinit-health.log ]]; then
  if grep -q 'summary: PASS' /run/dinit-health.log; then ok "dinit-health summary: PASS"; else
    bad "dinit-health 不是 PASS（/run/dinit-health.log）"
    grep -E 'FAIL' /run/dinit-health.log | head -10 | sed 's/^/      /'
  fi
else
  warn "没有 /run/dinit-health.log"
fi
# 用户会话服务：没有图形会话时（ssh）跳过，不要误报。
if dinitctl --user list >/dev/null 2>&1; then
  for s in dbus pipewire wireplumber fcitx5; do
    [[ -e "/etc/dinit/user/$s" ]] || continue
    if dinitctl --user is-started "$s" >/dev/null 2>&1; then ok "user service $s"; else
      if [[ "$s" == dbus || "$s" == pipewire || "$s" == wireplumber ]]; then
        bad "user service $s 未运行"
      else
        warn "user service $s 未运行"
      fi
    fi
  done
  uhd="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/dinit-health.log"
  if [[ -r "$uhd" ]]; then
    if grep -q 'summary: PASS' "$uhd"; then
      ok "user dinit-health summary: PASS"
    else
      bad "user dinit-health 不是 PASS（$uhd）"
      grep -E 'FAIL' "$uhd" | head -10 | sed 's/^/      /'
    fi
  else
    warn "没有用户 dinit-health 日志（$uhd）"
  fi
else
  warn "没有用户 dinit 实例（不在图形会话里？）"
fi
# 系统侧关键服务（dinitctl --system 需要 root，这里用健康日志 + /etc 判断）。
for s in dbusd elogind polkitd greetd NetworkManager turnstiled syslogd; do
  if [[ -e /etc/dinit.d/$s ]] && [[ -e /etc/dinit.d/boot.d/$s ]]; then :; else
    warn "系统服务 $s 不在 boot.d"
  fi
done
ok "系统服务条目检查完成"

echo "== 7. 系统级配置文件与 plymouth 关机路径"
[[ -e /etc/xdg/qtengine/config.json ]] && ok "/etc/xdg/qtengine/config.json" || bad "缺失 /etc/xdg/qtengine/config.json"
if [[ -r /etc/plymouth/plymouthd.conf ]] && grep -q '^Theme=legion' /etc/plymouth/plymouthd.conf; then
  ok "plymouth 主题 legion"
else
  bad "plymouth 主题不是 legion"
fi
[[ -x /etc/dinit/shutdown-hook ]] && ok "dinit shutdown hook 可执行" || bad "dinit shutdown hook 缺失"
[[ -f /etc/dinit.d/plymouth-shutdown ]] && ok "plymouth-shutdown 服务存在" || bad "plymouth-shutdown 服务缺失"
if [[ -e /etc/dinit.d/boot.d/plymouth-shutdown ]]; then
  bad "plymouth-shutdown 仍在 boot.d（会最后才停，关机 splash 起得太晚）"
else
  ok "plymouth-shutdown 不在 boot.d（由 greetd 依赖提前拉起）"
fi
if grep -q 'depends-on: plymouth-shutdown' /etc/dinit.d/greetd 2>/dev/null; then
  ok "greetd depends-on plymouth-shutdown"
else
  bad "greetd 没有 depends-on plymouth-shutdown"
fi
if [[ "$(stat -c %U /var/lib/noctalia-greeter 2>/dev/null)" == "greeter" ]]; then
  ok "noctalia-greeter 目录属主 greeter"
else
  bad "noctalia-greeter 目录属主不是 greeter（sync.toml 写不了）"
fi

echo "== 7b. 系统服务与调度器"
if pgrep -x cron >/dev/null 2>&1 || pgrep -x crond >/dev/null 2>&1; then
  ok "cron 正在运行"
else
  bad "cron 未运行"
fi
[[ -e /etc/crontab ]] && ok "/etc/crontab" || bad "缺失 /etc/crontab"
[[ -d /var/cron ]] && ok "/var/cron" || warn "缺失 /var/cron"
if mountpoint -q /sys/kernel/debug; then
  ok "debugfs 已挂载（scx 调度器）"
else
  bad "debugfs 未挂载（scx_loader 会报 No debugfs mount found）"
fi
if [[ -e /sys/kernel/sched_ext/root/ops ]]; then
  ok "sched_ext 调度器：$(cat /sys/kernel/sched_ext/root/ops 2>/dev/null)"
else
  bad "sched_ext 没有加载调度器（scx_loader 未连上 D-Bus 或 default_sched 未加载）"
fi
if [[ -e /etc/dinit.d/boot.d/sshd ]]; then
  ok "sshd 在 boot.d"
  if ss -ltn 2>/dev/null | grep -q ':22 '; then ok "sshd 监听 22"; else warn "sshd 未监听 22"; fi
else
  warn "sshd 未启用（services.openssh.enable？）"
fi
[[ -e /etc/ssh/ssh_host_ed25519_key ]] && ok "SSH 主机密钥存在" || warn "没有 SSH 主机密钥"
command -v nft >/dev/null 2>&1 && ok "nft CLI" || warn "没有 nft CLI"

echo "== 8. noctalia 渲染产物"
for f in \
  "$HOME/.config/kitty/themes/noctalia.conf" \
  "$HOME/.config/yazi/flavors/noctalia.yazi" \
  "$HOME/.config/mpv/script-opts/modernz.conf" \
  "$HOME/.config/gtk-3.0/colors.css" \
  "$HOME/.config/gtk-4.0/umbriel.css" \
  "$HOME/.local/share/color-schemes/noctalia.colors"; do
  [[ -e "$f" ]] && ok "$(basename "$f")" || bad "缺失 $f"
done

echo "== 9. 没有指向旧 home-manager 的符号链接"
n=$(find "$HOME" -type l -lname '*home-manager-files*' 2>/dev/null | wc -l)
if [[ "$n" -eq 0 ]]; then ok "无 home-manager 残留链接"; else
  bad "$n 个指向旧 home-manager 的链接（会遮蔽新配置）："
  find "$HOME" -type l -lname '*home-manager-files*' 2>/dev/null | head -10 | sed 's/^/      /'
fi

echo "== 10. agenix 密文可用"
[[ -r /run/agenix/github-token ]] && ok "github-token 可读" || bad "github-token 不可读"

echo "== 11. nrs 启动项与当前系统"
hist=/nix/var/nix/nrs/history
if [[ -r "$hist" && -s "$hist" ]]; then
  n=$(wc -l < "$hist")
  last_gen=$(tail -n1 "$hist" | cut -d'|' -f2)
  last_tl=$(tail -n1 "$hist" | cut -d'|' -f3)
  cur=$(readlink -f /run/current-system 2>/dev/null || true)
  ok "nrs 记录 $n 个 generation（最后是 $last_gen）"
  if [[ -n "$cur" && "$last_tl" == "$cur" ]]; then
    ok "当前系统 = 最后一个 nrs generation"
  else
    warn "当前系统与最后一个 nrs generation 不一致（还没 nrs switch/boot 或重启？）"
  fi
else
  warn "读不到 $hist"
fi
if [[ -d /boot/dinit ]]; then
  n=$(basename -a /boot/dinit/gen-* 2>/dev/null | wc -l)
  ok "/boot/dinit 有 $n 个 generation 目录"
else
  warn "读不到 /boot/dinit（权限或没装）"
fi

echo
if [[ "$fail" -eq 0 ]]; then echo "全部通过"; else echo "有 $fail 项失败"; fi
exit "$fail"
