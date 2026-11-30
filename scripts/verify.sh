#!/usr/bin/env bash
# 迁移后的运行时自检：在“已激活的系统”上跑，检查 hjem 链接、应用可执行文件、
# 持久化覆盖、fish 启动错误、失败单元、noctalia 渲染产物等。
# 用法：bash scripts/verify.sh [-v]
set -uo pipefail
: "${USER:=$(id -un)}"
HOST="$(hostname)"
VERBOSE=${1:-}
fail=0
ok()   { printf '  ok   %s\n' "$1"; }
bad()  { printf '  FAIL %s\n' "$1"; fail=$((fail+1)); }
warn() { printf '  warn %s\n' "$1"; }

hjem_manifest="/var/lib/hjem/manifest-${USER}.json"

echo "== 1. hjem 链接（依据 ${hjem_manifest}）"
if [[ -r "$hjem_manifest" ]]; then
  # manifest 是 JSON：{"files": [{"target": ..., "source": ...}, ...]}
  jq -r '.files[]? | [.target, .source] | @tsv' "$hjem_manifest" 2>/dev/null |
    while IFS=$'\t' read -r target source; do
      if [[ ! -e "$target" ]]; then echo "  FAIL 缺失 $target"; fi
      if [[ -n "${source:-}" && ! -e "$source" ]]; then echo "  FAIL 源缺失 $target -> $source"; fi
    done | tee /tmp/verify-hjem.txt
  n=$(grep -c FAIL /tmp/verify-hjem.txt 2>/dev/null || true)
  [[ "${n:-0}" -eq 0 ]] && ok "所有目标与源都存在" || { bad "$n 个 hjem 目标有问题"; }
else
  warn "读不到 $hjem_manifest（需要已完成一次 hjem 激活）"
fi

echo "== 2. desktop 文件的 Exec 是否可执行"
# 跳过上游 KDE 控制模块条目（Exec=systemsettings / kcmshell*，需要 KDE 设置程序）；
# 指向 $HOME 绝对路径的（用户自装 AppImage）只告警。
while IFS= read -r f; do
  [[ "$(basename "$f")" == kcm_*.desktop ]] && continue
  exec_line=$(sed -n 's/^Exec=//p' "$f" | head -1)
  [[ -z "$exec_line" ]] && continue
  bin=${exec_line%% *}; bin=${bin#env }; bin=${bin%% *}
  bin=${bin%\"} ; bin=${bin#\"}   # 去掉 Exec 里可能带的引号
  if [[ "$bin" = /* ]]; then
    if [[ ! -x "$bin" ]]; then
      case "$bin" in
        "$HOME"/*) warn "$(basename "$f"): 用户自装的 Exec 不存在 -> $bin" ;;
        *) bad "$(basename "$f"): Exec 不存在 -> $bin" ;;
      esac
    fi
  else
    command -v "$bin" >/dev/null 2>&1 || bad "$(basename "$f"): Exec 不在 PATH -> $bin"
  fi
done < <(find "$HOME/.local/share/applications" /run/current-system/sw/share/applications -name '*.desktop' 2>/dev/null)
ok "desktop 检查完成"

echo "== 3. fish 登录 shell 无启动错误"
err=$(fish -l -c 'true' 2>&1 >/dev/null)
if [[ -z "$err" ]]; then ok "fish -l 无输出"; else bad "fish 启动有输出：$err"; fi

echo "== 4. 持久化：已生效的挂载/链接 vs 持久化根内容"
# 不重新求值配置（完整求值要几分钟，且可能卡住）：已激活系统的 mount 表和
# 指向持久化根的符号链接，就是"当前登记并生效"的集合。
# home 的持久化根因机而异：Mech 是 btrfs 子卷 /persist-home，Legion 是 /persistent。
PERSIST_HOME_ROOT="${PERSIST_HOME_ROOT:-$([[ "$HOST" == "Mech" ]] && echo /persist-home || echo /persistent)}"
python3 - "$USER" "$PERSIST_HOME_ROOT" <<'PYEOF' || fail=$((fail+1))
import subprocess, sys, pathlib
user, root = sys.argv[1], sys.argv[2]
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
ALLOW = {".config/ELYTerminal", ".config/ELYTerminal/sessions.json", ".config/ELYTerminal/settings.json"}
orphans = sorted(p for p in paths if not covered(p) and not container(p) and p not in ALLOW)
for k in sorted(p for p in paths if p in ALLOW):
    print("  note  历史残留（未登记，保留）：", k)
if orphans:
    print(f"  FAIL 未登记却存在于 {root}：")
    for o in orphans: print("      ", o)
    sys.exit(1)
print(f"  ok    {root} 内容全部有登记")
PYEOF

echo "== 5. 家目录断链（排除 Steam 占位链接和浏览器 lock）"
n=$(find "$HOME" -xtype l 2>/dev/null | grep -vE '/Steam/|/lock$' | wc -l)
if [[ "$n" -eq 0 ]]; then ok "无异常断链"; else
  bad "$n 个断链："; find "$HOME" -xtype l 2>/dev/null | grep -vE '/Steam/|/lock$' | head -10 | sed 's/^/      /'
fi

echo "== 6. 系统与用户单元"
f1=$(systemctl --failed --no-legend 2>/dev/null | wc -l)
f2=$(systemctl --user --failed --no-legend 2>/dev/null | wc -l)
[[ "$f1" -eq 0 ]] && ok "系统单元无失败" || bad "$f1 个系统单元失败"
[[ "$f2" -eq 0 ]] && ok "用户单元无失败" || bad "$f2 个用户单元失败"

echo "== 7. 系统级配置文件"
for f in /etc/mpv/mpv.conf /etc/mpv/script-opts/modernz-locale.json /etc/xdg/swayimg/init.lua /etc/xdg/qtengine/config.json; do
  [[ -e "$f" ]] && ok "$f" || bad "缺失 $f"
done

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

echo
if [[ "$fail" -eq 0 ]]; then echo "全部通过"; else echo "有 $fail 项失败"; fi
exit "$fail"
