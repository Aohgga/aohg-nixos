# nrs：dinit 系统上的 nixos-rebuild 等价物。
#
# 与 systemd 版 nrs 的区别：没有 live switch。`switch` = 构建 + 运行 activate +
# 重启有变化的服务 + 健康检查通过后提交 loader 默认项；内核/initrd 仍然要
# 重启才能生效。
#
# systemd 版里的子命令（build/boot/test/update/bump/check/verify/diff/
# rollback/generations/gc/doctor）是这里的蓝本；`test`/`dry-activate` 在
# 没有 systemd 的情况下没有意义，换成了 dinit 的 boot/switch。
{ lib, pkgs, ... }:
let
  nrs = pkgs.writeShellScriptBin "nrs" ''
    set -euo pipefail

    # 仓库位置：REPO > NRS_DIR > 当前目录（如果在仓库根目录）> ~/.config/aohg-nixos/dinit
    if [ -n "''${REPO:-}" ]; then
      dir="$REPO"
    elif [ -n "''${NRS_DIR:-}" ]; then
      dir="$NRS_DIR"
    elif [ -f ./profiles/system.nix ] && [ -f ./default.nix ]; then
      dir="$PWD"
    else
      dir="$HOME/.config/aohg-nixos/dinit"
    fi

    # /proc/sys/kernel/hostname 一定有；这台 dinit 系统没有装 hostname(1)。
    host="''${NRS_HOST:-$(cat /proc/sys/kernel/hostname)}"
    # bootloader 参数由 boot.loader 选项生成到 /etc/nrs/bootloader.conf；
    # 环境变量（NRS_KEEP 等）优先，便于临时覆盖。
    max_generations=5
    install_base=/boot/dinit
    entries_dir=/boot/loader/entries
    loader_conf_path=/boot/loader/loader.conf
    history_path=/nix/var/nix/nrs/history
    pending_path=/nix/var/nix/nrs/boot-pending
    system_profile_path=/nix/var/nix/profiles/system
    timeout=3
    console_mode=max
    if [ -r /etc/nrs/bootloader.conf ]; then
      . /etc/nrs/bootloader.conf
    fi

    nom_on="''${NRS_NOM:-1}"
    keep="''${NRS_KEEP:-$max_generations}"
    base="''${NRS_BOOT_BASE:-$install_base}"
    entry_dir="''${NRS_ENTRY_DIR:-$entries_dir}"
    loader_conf="''${NRS_LOADER_CONF:-$loader_conf_path}"
    history="''${NRS_HISTORY:-$history_path}"
    pending="''${NRS_PENDING:-$pending_path}"
    system_profile="''${NRS_SYSTEM_PROFILE:-$system_profile_path}"

    # profile 选择：PROFILE/NRS_PROFILE > ./hosts/<主机>/profiles/<kind>.nix
    # > Legion 的 dsh profile。kind 可以用 NRS_VARIANT 换成 console。
    profile="''${PROFILE:-''${NRS_PROFILE:-}}"
    if [ -z "$profile" ]; then
      kind="''${NRS_VARIANT:-dsh}"
      if [ -f "$dir/hosts/$host/profiles/$kind.nix" ]; then
        profile="./hosts/$host/profiles/$kind.nix"
      else
        profile="./hosts/Legion/profiles/dsh.nix"
      fi
    fi

    local_pkgs=()
    BUMP_CHANGED=0
    BUMP_SHOW_HEADER=0
    installed_gen=""
    installed_entry=""

    die() { echo "nrs: $*" >&2; exit 1; }
    need_root() { sudo -v || die "需要 sudo 权限"; }

    usage() {
      cat <<'EOF'
    用法: nrs [操作] [额外参数...]

    操作:
    ${usageBlock}

    环境变量:
      REPO / NRS_DIR   配置目录，默认 $HOME/.config/aohg-nixos/dinit
      NRS_HOST         主机名，默认当前 hostname（决定 hosts/<主机> 与
                       nixosConfigurations.<主机>）
      PROFILE          传给 profiles/system.nix 的 --arg profile；
      NRS_PROFILE      不设时用 ./hosts/<主机>/profiles/<NRS_VARIANT>.nix
      NRS_VARIANT      dsh（默认）或 console
      NRS_NOM=0        关闭 nom 的输出渲染
      NRS_KEEP         覆盖 boot.loader.maxGenerations（默认读 /etc/nrs/bootloader.conf）
      NRS_GC_AGE       nrs gc 传给 nix-collect-garbage 的年龄，默认 14d
      NRS_DIFF=1       nrs bump/update 后打印完整 diff（默认只打 --stat）
      NRS_SKIP_HEALTH=1  nrs switch 不在提交 loader 默认项前运行 dinit-health
      NRS_LOCK_FILE    nrs 的并发锁文件（默认 $XDG_RUNTIME_DIR/nrs.lock）

    附加参数原样传给 nix-build（例如 --no-out-link、-L）。

    示例:
      nrs                    # 等于 nrs switch
      nrs boot               # 只装成下次启动的启动项
      nrs build --no-out-link
      nrs plan               # 预览将启停/重启哪些服务
      nrs list               # 已安装的 generation 和 loader 默认项
      nrs rollback           # 回滚到上一代
      nrs generations
      nrs diff               # 预览包变化
      nrs update             # tack update + 本地包
      nrs bump helium        # 只更新一个本地包
      nrs verify             # 装机后自检
      nrs gc                 # 清理旧代际
      nrs doctor             # 检查环境
    EOF
    }

    # ---- 构建 ------------------------------------------------------------

    toplevel_of() {
      # toplevel 是构建产物（result-sys），entry 里没有它。
      readlink -f "$dir/result-sys"
    }

    do_build() {
      cd "$dir"
      # 通过 nom 渲染 nix 日志，除非 NRS_NOM=0（或没装 nom）。
      if [ "$nom_on" = "0" ] || ! command -v nom >/dev/null 2>&1; then
        nix-build profiles/system.nix -A bootFiles --arg profile "$profile" "$@"
      else
        nix-build profiles/system.nix -A bootFiles --arg profile "$profile" \
          --log-format internal-json "$@" 2>&1 | nom --json
      fi
      # toplevel 单独构建/链接为 result-sys（activate 与 nix-env 需要它）。
      nix-build profiles/system.nix -A toplevel --arg profile "$profile" -o result-sys >/dev/null
    }

    do_check() {
      # 用 `nix eval ... .drvPath` 而不是 nix-instantiate：完整求值一遍
      # （包括 derivations），但不会留下 .drv/GC root，也没有
      # "you did not specify --add-root" 那条警告。
      ( cd "$dir" && nix eval --raw --file profiles/system.nix \
          --arg profile "$profile" bootFiles.drvPath >/dev/null )
      echo "nrs: 配置求值通过（$profile）"
    }

    check_config() {
      ( cd "$dir" && nix eval --raw --file default.nix \
          "nixosConfigurations.$host.config.system.build.toplevel.drvPath" >/dev/null )
    }

    do_diff() {
      local new
      new=$( cd "$dir" && nix build -f default.nix --no-link --print-out-paths \
        "nixosConfigurations.$host.config.system.build.toplevel" )
      nix store diff-closures "$(readlink -f /run/current-system)" "$new"
    }

    # ---- /boot 安装与 generation ----------------------------------------

    max_gen() {
      if [ -f "$history" ]; then
        awk -F'|' 'NF >= 4 && ($2 + 0) > m { m = $2 + 0 } END { print m + 0 }' "$history"
      else
        echo 0
      fi
    }

    set_loader_default() {
      local gen=$1
      local entry="''${2:-dinit-gen-$gen.conf}"
      if sudo test -f "$loader_conf"; then
        sudo sed -i -e '/^default[[:space:]]/d' -e '/^timeout[[:space:]]/d' \
          -e '/^console-mode[[:space:]]/d' "$loader_conf"
      else
        echo "# managed by nrs" | sudo tee "$loader_conf" >/dev/null
      fi
      {
        echo "default $entry"
        echo "timeout ''${timeout:-3}"
        echo "console-mode ''${console_mode:-keep}"
      } | sudo tee -a "$loader_conf" >/dev/null
    }

    loader_default() {
      sudo sed -n 's/^default[[:space:]]*//p' "$loader_conf" 2>/dev/null | head -n1 || true
    }

    write_boot_pending() {
      local tl=$1 prev=$2
      sudo mkdir -p "$(dirname "$pending")"
      printf '%s|%s\n' "$tl" "$prev" | sudo tee "$pending" >/dev/null
    }

    clear_boot_pending() {
      sudo rm -f "$pending"
    }

    prune() {
      local max=$1 keep_from old
      keep_from=$((max - keep + 1))
      [ -f "$history" ] || return 0
      old=$(awk -F'|' -v k="$keep_from" 'NF >= 4 && ($2 + 0) < k { print $2 }' "$history" | sort -n -u)
      for old_gen in $old; do
        # 删除该 generation 的 entry 与内核/initrd 目录
        # kernel/initrd 目录
        sudo rm -f "$entry_dir/dinit-gen-$old_gen.conf"
        sudo rm -rf "$base/gen-$old_gen"
      done
    }

    install_boot() {
      local tl gen last last_gen last_tl last_bf reused=0
      local commit_default="''${1:-1}"
      local prev_default=""
      bootfiles=$(readlink -f "$dir/result")
      [ -d "$bootfiles/dinit" ] || die "result 不是启动文件构建产物（先 nrs build）"
      [ -f "$bootfiles/loader/entries/dinit.conf" ] || die "result 里没有 loader/entries/dinit.conf"
      tl=$(toplevel_of)
      [ -n "$tl" ] || die "无法从启动项里读出 toplevel"
      if [ "$commit_default" = 1 ]; then
        prev_default=$(loader_default)
      fi

      # 重复 nrs 会生成一堆内容完全相同的 generation（/boot 和 store 都会
      # 被它们撑大）。最新一代的 toplevel 和启动文件都没变时，只把 loader
      # 默认项指回去，不再复制。
      if [ -f "$history" ] && [ -s "$history" ]; then
        last=$(tail -n1 "$history")
        IFS='|' read -r _last_ts last_gen last_tl last_bf <<<"$last"
        if [ "''${last_tl:-}" = "$tl" ] && [ "''${last_bf:-}" = "$bootfiles" ] &&
           sudo test -f "$entry_dir/dinit-gen-$last_gen.conf"; then
          if [ "$commit_default" = 1 ]; then
            set_loader_default "$last_gen"
            write_boot_pending "$tl" "$prev_default"
          fi
          installed_gen="$last_gen"
          installed_entry="dinit-gen-$last_gen.conf"
          reused=1
        fi
      fi
      if [ "$reused" = 1 ]; then
        sudo nix-env -p "$system_profile" --set "$tl"
        echo "nrs: 配置未变化，复用 generation $last_gen（$tl）"
        echo "nrs: 重启后生效（sudo reboot 或 loginctl reboot）"
        return 0
      fi

      gen=$(( $(max_gen) + 1 ))
      sudo env NRS_TIMEOUT="$timeout" NRS_CONSOLE_MODE="$console_mode" \
        "$bootfiles/install" "$gen" "$base" "$entry_dir" "$loader_conf" \
        "$(cat /etc/machine-id 2>/dev/null || true)" "$commit_default"
      installed_gen="$gen"
      installed_entry="dinit-gen-$gen.conf"
      if [ "$commit_default" = 1 ]; then
        write_boot_pending "$tl" "$prev_default"
      fi
      sudo nix-env -p "$system_profile" --set "$tl"
      sudo mkdir -p /nix/var/nix/nrs
      sudo ln -sfn "$bootfiles" /nix/var/nix/gcroots/nrs-bootfiles
      echo "$(date +%s)|$gen|$tl|$bootfiles" | sudo tee -a "$history" >/dev/null
      prune "$gen"
      echo "nrs: 已安装 generation $gen（$tl）"
      echo "nrs: 启动文件重启后生效（sudo reboot 或 loginctl reboot）"
    }

    # ---- switch ----------------------------------------------------------

    restart_changed() {
      local old_etc=$1 new_etc=$2 dry_run="''${3:-0}"
      local changed="" added="" removed="" oldboot="" newboot="" f n
      # 这些服务热重启会把当前会话/网络/DBus 一起带走，只提示。
      # plymouth-shutdown 还要额外保护：它的 stop-command 会 SIGKILL 持有
      # DRM 的合成器并启动关机 splash，热切换时停它等于杀掉当前会话。
      local protected=" dbusd elogind polkitd turnstiled greetd udevd NetworkManager accounts-daemon plymouth-shutdown "
      # 启停状态由 boot.d 链接决定，不是服务文件是否存在：禁用服务仍保留
      # 服务文件。先收集新旧 boot.d 集合，再比较新增/移除和内容变化。
      for f in "$old_etc"/boot.d/*; do
        [ -e "$f" ] || [ -L "$f" ] || continue
        oldboot="$oldboot $(basename "$f")"
      done
      for f in "$new_etc"/boot.d/*; do
        [ -e "$f" ] || [ -L "$f" ] || continue
        n=$(basename "$f")
        newboot="$newboot $n"
        case " $oldboot " in
          *" $n "*) ;;
          *) added="$added $n" ;;
        esac
      done
      for n in $oldboot; do
        case " $newboot " in
          *" $n "*) ;;
          *) removed="$removed $n" ;;
        esac
      done
      for f in "$new_etc"/*; do
        [ -f "$f" ] || continue
        n=$(basename "$f")
        case " $newboot " in
          *" $n "*) ;;
          *) continue ;;
        esac
        if [ -f "$old_etc/$n" ] && ! cmp -s "$f" "$old_etc/$n"; then
          changed="$changed $n"
        fi
      done
      for n in $removed; do
        case "$protected" in
          *" $n "*)
            if [ "$dry_run" = 1 ]; then
              echo "nrs: 计划移除 $n（受保护，热切换时保持运行）"
            else
              echo "nrs: $n 已从 boot.d 移除；保持运行（重启后按新依赖顺序生效）"
            fi
            ;;
          *)
            if [ "$dry_run" = 1 ]; then
              echo "nrs: 计划停止已移除的服务 $n"
            else
              echo "nrs: 停止已移除的服务 $n"
              sudo dinitctl stop "$n" >/dev/null 2>&1 || true
            fi
            ;;
        esac
      done
      for n in $added; do
        if [ "$dry_run" = 1 ]; then
          echo "nrs: 计划启动新服务 $n"
        else
          echo "nrs: 启动新服务 $n"
          sudo dinitctl start "$n" >/dev/null 2>&1 || true
        fi
      done
      for n in $changed; do
        case "$protected" in
          *" $n "*)
            if [ "$dry_run" = 1 ]; then
              echo "nrs: 计划变更 $n（受保护，热切换时保持运行）"
            else
              echo "nrs: $n 有变化；保持运行（重启后生效）"
            fi
            ;;
          *)
            if [ "$dry_run" = 1 ]; then
              echo "nrs: 计划 reload/restart $n"
            else
              sudo dinitctl reload "$n" >/dev/null 2>&1 || true
              if sudo dinitctl is-started "$n" >/dev/null 2>&1; then
                echo "nrs: 重启 $n"
                sudo dinitctl restart "$n" >/dev/null 2>&1 || echo "nrs: 无法重启 $n" >&2
              fi
            fi
            ;;
        esac
      done
    }

    do_switch() {
      need_root
      do_build "$@"
      install_boot 0
      local tl old_etc new_etc
      tl=$(toplevel_of)
      old_etc=$(readlink -f /etc/dinit.d 2>/dev/null || true)
      echo "nrs: 正在对 $tl 执行 activation"
      sudo "$tl/activate"
      sudo rm -f /run/boot/activation.failed
      sudo ln -sfn "$tl" /run/current-system
      new_etc=$(readlink -f /etc/dinit.d 2>/dev/null || true)
      if [ -x /etc/dinit/cgroup-setup ]; then
        if ! sudo /etc/dinit/cgroup-setup; then
          sudo touch /run/boot/cgroup-setup.failed 2>/dev/null || true
          die "cgroup setup 失败；loader 默认项保持不变"
        fi
        sudo rm -f /run/boot/cgroup-setup.failed
      fi
      if [ -n "$old_etc" ] && [ -n "$new_etc" ] && [ "$old_etc" != "$new_etc" ]; then
        restart_changed "$old_etc" "$new_etc"
      fi
      if [ "''${NRS_SKIP_HEALTH:-0}" != 1 ] && [ -x /run/current-system/sw/bin/dinit-health ]; then
        if ! sudo /run/current-system/sw/bin/dinit-health; then
          die "dinit-health 检查失败；loader 默认项未提交，仍指向旧 generation"
        fi
      fi
      [ -n "$installed_gen" ] || die "内部错误：没有记录本次安装的 generation"
      local prev_default
      prev_default=$(loader_default)
      set_loader_default "$installed_gen" "$installed_entry"
      write_boot_pending "$tl" "$prev_default"
      echo "nrs: 已切换到 $tl"
      echo "nrs: loader 默认项已提交为 generation $installed_gen"
      echo "nrs: 内核/initrd 重启后生效；会话服务需要重新登录"
    }

    # ---- plan ------------------------------------------------------------

    do_plan() {
      do_build "$@"
      local tl old_etc new_etc
      tl=$(toplevel_of)
      echo "nrs: 新系统 $tl"
      old_etc=$(readlink -f /etc/dinit.d 2>/dev/null || true)
      ( cd "$dir" && nix-build profiles/system.nix --arg profile "$profile" \
          -A sys.config.system.build.dinitServices -o result-services >/dev/null )
      new_etc=$(readlink -f "$dir/result-services")
      if [ -n "$old_etc" ] && [ -n "$new_etc" ]; then
        restart_changed "$old_etc" "$new_etc" 1
      else
        echo "nrs: 无法读取当前/新 dinit 服务目录；跳过服务计划" >&2
      fi
      echo "nrs: 计划完成（未 activation、未重启服务、未修改 loader 默认项）"
      echo "nrs: 实际 switch 还会重跑 cgroup 同步，并只在 activation + dinit-health 通过后提交 loader 默认项"
    }

    # ---- list / rollback / generations -----------------------------------

    do_list() {
      local entries="" default="" current="" ts gen tl bf flavor mark
      entries=$(sudo ls "$entry_dir" 2>/dev/null || true)
      default=$(sudo sed -n 's/^default[[:space:]]*//p' "$loader_conf" 2>/dev/null || true)
      current=$(readlink -f /run/current-system 2>/dev/null || true)
      if [ -f "$history" ] && [ -s "$history" ]; then
        printf '%s%3s  %-16s  %s\n' " " "gen" "installed" "toplevel"
        while IFS='|' read -r ts gen tl bf; do
          [ -n "$gen" ] || continue
          mark=" "
          [ "$tl" = "$current" ] && mark="*"
          printf '%s%3s  %-16s  %s\n' "$mark" "$gen" \
            "$(date -d "@$ts" '+%Y-%m-%d %H:%M')" "$tl"
        done <"$history"
        echo "  * = 当前运行的系统"
      else
        echo "(nothing installed by nrs yet)"
      fi
      if [ -n "$default" ]; then
        echo "loader default: $default"
      else
        echo "loader default: （读不到 $loader_conf，需要 sudo）"
      fi
    }

    do_rollback() {
      need_root
      local cur target line ts gen tl bf
      cur=$(sudo sed -n 's/^default[[:space:]]*//p' "$loader_conf" 2>/dev/null \
        | sed -n 's/.*gen-\([0-9][0-9]*\)\.conf/\1/p' || true)
      [ -n "$cur" ] || cur=$(max_gen)
      target="''${1:-}"
      if [ -n "$target" ]; then
        line=$(awk -F'|' -v g="$target" 'NF >= 4 && ($2 + 0) == g { print; exit }' "$history")
      else
        line=$(awk -F'|' -v c="$cur" 'NF >= 4 && ($2 + 0) < c' "$history" \
          | sort -t'|' -k2,2n | tail -n 1)
      fi
      [ -n "$line" ] || die "没有可回滚的上一代（当前 $cur）"
      IFS='|' read -r ts gen tl bf <<<"$line"
      if sudo test -f "$entry_dir/dinit-gen-$gen.conf"; then
        set_loader_default "$gen"
      else
        die "generation $gen 在 /boot 里已被清理"
      fi
      sudo nix-env -p "$system_profile" --set "$tl"
      clear_boot_pending
      echo "nrs: loader 默认项现在是 generation $gen（$tl）；重启后生效"
    }

    do_generations() {
      do_list
      echo
      echo "== system profile =="
      sudo nix-env -p "$system_profile" --list-generations 2>/dev/null | tail -n 20 \
        || echo "（需要 sudo 才能列出）"
    }

    do_gc() {
      need_root
      sudo nix-env -p "$system_profile" --delete-generations +"$keep" || true
      if [ "$(max_gen)" -gt 0 ]; then
        prune "$(max_gen)"
      fi
      sudo nix-collect-garbage --delete-older-than "''${NRS_GC_AGE:-14d}"
      do_list
    }

    # ---- 本地包 ----------------------------------------------------------

    load_updatable_pkgs() {
      local f="$dir/pkgs/updatable.txt"
      if [ ! -r "$f" ]; then
        echo "nrs: 读不到 $f" >&2
        return 1
      fi
      mapfile -t local_pkgs < <(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$f")
      if [ "''${#local_pkgs[@]}" -eq 0 ]; then
        echo "nrs: $f 里没有包名" >&2
        return 1
      fi
    }

    bump_pkgs() {
      local fail=0 changed=0 p out ver
      local updated=()
      if [ "$BUMP_SHOW_HEADER" = 1 ]; then
        echo "── 本地包 ──"
      fi
      for p in "$@"; do
        if ! out=$(cd "$dir" && nix-update --quiet -f scripts/update-pkgs.nix "$p" 2>&1); then
          echo "[✗] $p 更新失败" >&2
          printf '%s\n' "$out" | sed 's/^/    /' >&2
          fail=1
        elif ver=$(printf '%s\n' "$out" | sed -n 's/^Not updating version, already //p') && [ -n "$ver" ]; then
          echo "[✓] $p $ver（最新）"
        elif ver=$(printf '%s\n' "$out" | sed -n 's/^Update \(.*\) in .*/\1/p') && [ -n "$ver" ]; then
          echo "[↑] $p ''${ver/ -> / → }"
          updated+=("$p")
          changed=1
        else
          # nix-update 的措辞随版本变化：退出码 0 就当“没有更新”，
          # NRS_VERBOSE=1 时再把原始输出打出来。
          echo "[✓] $p（无变化）"
          if [ "''${NRS_VERBOSE:-0}" = 1 ]; then
            printf '%s\n' "$out" | sed 's/^/    /'
          fi
        fi
      done
      if [ "''${#updated[@]}" -gt 0 ]; then
        echo "── 依赖检测（只求值，不构建）──"
        for p in "''${updated[@]}"; do
          if out=$(cd "$dir" && nix eval --raw --file scripts/update-pkgs.nix \
              --argstr system x86_64-linux "$p.drvPath" 2>&1); then
            echo "[✓] $p 依赖可解析"
          else
            echo "[✗] $p 依赖检测失败：" >&2
            printf '%s\n' "$out" | tail -5 | sed 's/^/    /' >&2
            fail=1
          fi
        done
      fi
      if [ "$changed" = 1 ]; then
        BUMP_CHANGED=1
        if [ "''${NRS_DIFF:-0}" = 1 ]; then
          (cd "$dir" && git --no-pager diff)
        else
          (cd "$dir" && git --no-pager diff --stat)
        fi
      fi
      return "$fail"
    }

    do_bump() {
      local rc=0
      if [ "$#" -gt 0 ]; then
        bump_pkgs "$@" || rc=1
      elif load_updatable_pkgs; then
        bump_pkgs "''${local_pkgs[@]}" || rc=1
      else
        rc=1
      fi
      if [ "$BUMP_CHANGED" = 1 ]; then
        echo "── 求值检测 ──"
        check_config || rc=1
      fi
      return "$rc"
    }

    do_update() {
      local rc=0
      # 用系统里的 tack（运行时依赖），TACK_NIX_CONF_TOKENS=1 复用
      # nix.conf 里的 GitHub token（agenix 解出来的 /run/agenix/github-token）。
      ( cd "$dir" && TACK_NIX_CONF_TOKENS=1 tack update ) || rc=1
      if load_updatable_pkgs; then
        BUMP_SHOW_HEADER=1
        bump_pkgs "''${local_pkgs[@]}" || rc=1
      else
        rc=1
      fi
      if [ "$BUMP_CHANGED" = 1 ]; then
        echo "── 求值检测 ──"
        check_config || rc=1
      fi
      return "$rc"
    }

    # ---- verify / doctor -------------------------------------------------

    do_verify() {
      if [ -f "$dir/scripts/verify.sh" ]; then
        bash "$dir/scripts/verify.sh" "$@"
      elif [ -f "$dir/scripts/check.sh" ]; then
        bash "$dir/scripts/check.sh" "$@"
      else
        die "找不到 $dir/scripts/verify.sh"
      fi
    }

    do_doctor() {
      local fail=0 use free root bootmnt
      echo "── 环境 ──"
      if [ -d "$dir" ]; then
        echo "[✓] 配置目录 $dir"
      else
        echo "[✗] 配置目录不存在：$dir" >&2
        fail=1
      fi
      if [ -f "$dir/profiles/system.nix" ]; then
        echo "[✓] profiles/system.nix"
      else
        echo "[✗] 缺少 profiles/system.nix" >&2
        fail=1
      fi
      if [ -f "$dir/hosts/$host/default.nix" ]; then
        echo "[✓] 主机 $host（$profile）"
      else
        echo "[!] 没有 hosts/$host（NRS_HOST=$host）"
      fi
      if [ -n "$(git -C "$dir" status --porcelain 2>/dev/null)" ]; then
        echo "[!] git 工作区有未提交改动"
      else
        echo "[✓] git 工作区干净"
      fi
      for c in nix-build nix-instantiate tack; do
        if command -v "$c" >/dev/null 2>&1; then echo "[✓] $c"; else echo "[✗] 缺少 $c" >&2; fail=1; fi
      done
      if command -v nom >/dev/null 2>&1; then echo "[✓] nom"; else echo "[!] 没有 nom（NRS_NOM=0 一样能用）"; fi

      bootmnt=$(findmnt -no TARGET,FSTYPE /boot 2>/dev/null || true)
      if [ -n "$bootmnt" ]; then
        echo "[✓] /boot 挂载：$bootmnt"
      else
        echo "[!] /boot 没有单独挂载"
      fi
      free=$(df -Pm /boot 2>/dev/null | awk 'NR==2 { print $4 }')
      # 每个 generation 会存内核/initrd 或其打包镜像（几十 MB）
      # ≈ 85MB；装新的一代之前要先有这么多空间（安装完才会 prune）。
      if [ -n "$free" ] && [ "$free" -gt 150 ]; then
        echo "[✓] /boot 剩余 ''${free}MB（一代约 85MB，保留 $keep 代）"
      else
        echo "[!] /boot 剩余 ''${free:-?}MB（一代约 85MB，可能装不下）"
      fi
      for use in / /nix; do
        free=$(df -Pm "$use" 2>/dev/null | awk 'NR==2 { print $4 }')
        if [ -n "$free" ] && [ "$free" -gt 2048 ]; then
          echo "[✓] $use 剩余 ''${free}MB"
        else
          echo "[!] $use 剩余 ''${free:-?}MB"
        fi
      done

      root=/persistent
      if [ "$host" = "Mech" ]; then root=/persist-home; fi
      if findmnt -no TARGET "$root" >/dev/null 2>&1; then
        echo "[✓] 持久化根 $root 已挂载"
      else
        echo "[!] 持久化根 $root 未挂载"
      fi

      for s in github-token mihomo-config user-password; do
        if [ -r "/run/agenix/$s" ]; then
          echo "[✓] secret $s 可读"
        elif [ "$s" = github-token ]; then
          echo "[!] secret $s 不可读（系统未激活？）"
        fi
      done

      if [ "$(cat /proc/1/comm 2>/dev/null)" = "dinit" ]; then
        echo "[✓] PID 1 是 dinit"
      else
        echo "[✗] PID 1 不是 dinit" >&2
        fail=1
      fi
      if [ -f /run/dinit-health.log ]; then
        if grep -q FAIL /run/dinit-health.log; then
          echo "[✗] dinit-health 报告 FAIL（/run/dinit-health.log）" >&2
          fail=1
        else
          echo "[✓] dinit-health 干净"
        fi
      else
        echo "[!] 还没有 /run/dinit-health.log"
      fi
      if grep -q ':1ED2 ' /proc/net/tcp 2>/dev/null; then
        echo "[✓] 代理 127.0.0.1:7890 在监听"
      else
        echo "[!] 代理 127.0.0.1:7890 未监听"
      fi
      return "$fail"
    }

    do_version() {
      local rev
      rev=$(git -C "$dir" rev-parse --short HEAD 2>/dev/null || echo unknown)
      echo "nrs $rev ($dir)"
      echo "host: $host    profile: $profile"
      echo "installed generations: $(max_gen)"
    }

    # ---- 分发 ------------------------------------------------------------

    op="''${1:-switch}"
    if [ "$#" -gt 0 ]; then
      shift
    fi

    # Serialize mutating actions.  The default lock lives in the user's
    # runtime directory (or /tmp when no session exists); NRS_LOCK_FILE can
    # point at a fixed path shared by root and unprivileged invocations.
    case "$op" in
      build | boot | switch | rollback | gc | update | bump | diff | plan)
        lock_file="''${NRS_LOCK_FILE:-''${XDG_RUNTIME_DIR:-/tmp}/nrs.lock}"
        exec 200>"$lock_file"
        if ! ${pkgs.util-linux}/bin/flock -n 200; then
          die "另一个 nrs 正在运行（锁文件 $lock_file）"
        fi
        ;;
    esac

    case "$op" in
      build)
        do_build "$@"
        ;;
      boot)
        need_root
        do_build "$@"
        install_boot
        ;;
      switch)
        do_switch "$@"
        ;;
      plan)
        do_plan "$@"
        ;;
      list)
        do_list
        ;;
      rollback)
        do_rollback "$@"
        ;;
      generations)
        do_generations
        ;;
      diff)
        do_diff "$@"
        ;;
      check)
        do_check
        ;;
      verify)
        do_verify "$@"
        ;;
      update)
        do_update "$@"
        ;;
      bump)
        do_bump "$@"
        ;;
      gc)
        do_gc
        ;;
      doctor)
        do_doctor
        ;;
      version | --version | -V)
        do_version
        ;;
      help | -h | --help)
        usage
        ;;
      *)
        echo "nrs: 未知操作 '$op'" >&2
        usage >&2
        exit 2
        ;;
    esac
  '';

  # 子命令的唯一来源：usage、bash 补全和 fish 补全都由它生成。
  ops = [
    { name = "build"; desc = "只构建启动文件"; }
    { name = "boot"; desc = "构建并安装为新的启动项"; }
    { name = "switch"; desc = "构建 + 激活 + 健康检查通过后提交启动项（默认）"; }
    { name = "plan"; desc = "构建并预览 switch 的服务启停/重启计划（不激活）"; }
    { name = "list"; desc = "列出已安装的 generation 与 loader 默认项"; }
    { name = "rollback"; desc = "把 loader 指回上一代"; }
    { name = "generations"; desc = "列出 nrs 历史和 system profile 代际"; }
    { name = "diff"; desc = "构建新系统并对比当前系统的包变化"; }
    { name = "check"; desc = "只求值配置（不构建）"; }
    { name = "verify"; desc = "装机后自检（aohg.home、持久化、服务等）"; }
    { name = "update"; desc = "tack update + 更新本地包"; }
    { name = "bump"; desc = "只更新 pkgs/updatable.txt 里的本地包"; }
    { name = "gc"; desc = "清理旧代际与 store"; }
    { name = "doctor"; desc = "检查环境前置条件（/boot、secrets、挂载、代理）"; }
    { name = "version"; desc = "显示 nrs 版本"; }
    { name = "help"; desc = "显示本帮助"; }
  ];

  # 名字列宽 14，与原来的 usage 对齐一致。
  usageLine =
    o: "    ${o.name}${lib.strings.replicate (14 - builtins.stringLength o.name) " "}${o.desc}";
  usageBlock = builtins.concatStringsSep "\n" (map usageLine ops);

  subcommands = builtins.concatStringsSep " " (map (o: o.name) ops);

  fishCompletions = builtins.concatStringsSep "\n" (
    map (o: "complete -c nrs -f -n '__fish_use_subcommand' -a ${o.name} -d '${o.desc}'") ops
    ++ [
      "complete -c nrs -f -n '__fish_seen_subcommand_from bump' -a '(cat \"$NRS_DIR/pkgs/updatable.txt\" 2>/dev/null; cat \"$HOME/.config/aohg-nixos/dinit/pkgs/updatable.txt\" 2>/dev/null)'"
      "complete -c nrs -f -n '__fish_seen_subcommand_from rollback' -a '(cat /nix/var/nix/nrs/history 2>/dev/null | cut -d\"|\" -f2)'"
    ]
  );

  bashCompletions = ''
    _nrs_complete() {
      local cur="''${COMP_WORDS[COMP_CWORD]}"
      if [ "$COMP_CWORD" -eq 1 ]; then
        COMPREPLY=($(compgen -W "${subcommands}" -- "$cur"))
      elif [ "''${COMP_WORDS[1]}" = "bump" ]; then
        local file="''${NRS_DIR:-''${REPO:-$HOME/.config/aohg-nixos/dinit}}/pkgs/updatable.txt"
        if [ -r "$file" ]; then
          COMPREPLY=($(compgen -W "$(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$file")" -- "$cur"))
        fi
      elif [ "''${COMP_WORDS[1]}" = "rollback" ]; then
        COMPREPLY=($(compgen -W "$(cut -d'|' -f2 /nix/var/nix/nrs/history 2>/dev/null)" -- "$cur"))
      fi
    }
    complete -F _nrs_complete nrs
  '';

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
  _module.args = {
    inherit nrs;
  };

  system.build.nrsBootConfirm = bootConfirm;
  dinit.services.nrs-boot-confirm = {
    type = "process";
    command = "${bootConfirm}";
    depends-on = [ "local-fs" ];
    restart = false;
    "log-type" = "buffer";
  };

  environment.systemPackages = [
    nrs

    # fish 的 vendor 补全目录在系统 profile 下，放这里就不必再写一份 home 模块。
    (pkgs.writeTextDir "share/fish/vendor_completions.d/nrs.fish" (fishCompletions + "\n"))

    # bash 补全放进系统 profile 的 share/bash-completion/completions；
    # 这个 dinit 框架没有 `programs.bash` 模块，装了 bash-completion 时
    # 会自动被读到，不装也无害。
    (pkgs.writeTextDir "share/bash-completion/completions/nrs" bashCompletions)
  ];

  # 否则 writeTextDir 里的 share/bash-completion 不会被链接进 system profile。
  environment.pathsToLink = [ "/share/bash-completion" ];
    aohg.persistence.home.directories = [
      ".config/aohg-nixos"
    ];
}
