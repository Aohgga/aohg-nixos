# nrs：dinit 系统上最小化的 nixos-rebuild 等价物（构建、安装到 /boot、
# 登记一个 generation、列出历史、回滚）。
{ pkgs, ... }:
let
  nrs = pkgs.writeShellScriptBin "nrs" ''
    set -euo pipefail

    # 默认仓库位置：REPO 环境变量 > 当前目录（如果在仓库根目录）> ~/.config/aohg-nixos
    if [ -n "''${REPO:-}" ]; then
      REPO="$REPO"
    elif [ -f ./profiles/system.nix ] && [ -f ./default.nix ]; then
      REPO="$PWD"
    else
      REPO="$HOME/.config/aohg-nixos"
    fi
    PROFILE="''${PROFILE:-./hosts/Legion/profiles/dsh.nix}"
    BASE=/boot/dinit
    ENTRY_DIR=/boot/loader/entries
    LOADER_CONF=/boot/loader/loader.conf
    HISTORY=/nix/var/nix/nrs/history
    SYSTEM_PROFILE=/nix/var/nix/profiles/system
    KEEP=5

    die() { echo "nrs: $*" >&2; exit 1; }

    usage() {
      cat <<'EOF'
    nrs build                 只构建启动文件
    nrs boot                  构建并安装为新的启动项（默认）
    nrs boot-uki              同上，但使用 UKI（单个 .efi）启动项
    nrs switch                构建并安装 + 立即切换 + 重启有变化的服务
    nrs list                  列出已安装的 generation 和 loader 默认项
    nrs rollback              把 loader 指回上一个 generation

    每次安装都有自己的 /boot/dinit/gen-N 目录和
    /boot/loader/entries/dinit-gen-N.conf，所以 systemd-boot 菜单可以选回
    旧世代。内核和 initrd 只在重启后生效。
    EOF
    }

    toplevel_of() {
      sed -n 's/.*init=\(.*\)\/init/\1/p' "$REPO/result/loader/entries/dinit.conf"
    }

    do_build() {
      cd "$REPO"
      # 与旧 nrs 行为相同：通过 nom 渲染 nix 日志，除非
      # NRS_NOM=0（或未安装 nom）。
      nom_on="''${NRS_NOM:-1}"
      if [ "$nom_on" = "0" ] || ! command -v nom >/dev/null 2>&1; then
        nix-build profiles/system.nix -A bootFiles --arg profile "$PROFILE" "$@"
      else
        nix-build profiles/system.nix -A bootFiles --arg profile "$PROFILE" \
          --log-format internal-json "$@" 2>&1 | nom --json
      fi
    }

    max_gen() {
      if [ -f "$HISTORY" ]; then
        awk -F'|' 'NF >= 4 && ($2 + 0) > m { m = $2 + 0 } END { print m + 0 }' "$HISTORY"
      else
        echo 0
      fi
    }

    set_loader_default() {
      gen=$1
      entry="''${2:-dinit-gen-$gen.conf}"
      if sudo test -f "$LOADER_CONF"; then
        sudo sed -i -e '/^default[[:space:]]/d' -e '/^timeout[[:space:]]/d' "$LOADER_CONF"
      else
        echo "# managed by nrs" | sudo tee "$LOADER_CONF" >/dev/null
      fi
      {
        echo "default $entry"
        echo "timeout 3"
      } | sudo tee -a "$LOADER_CONF" >/dev/null
    }

    set_entry() {
      gen=$1
      tl=$2
      prefer="''${3:-classic}"
      built=$(date +%Y-%m-%d)
      machine_id=$(cat /etc/machine-id 2>/dev/null || true)
      # 用于 title 的 NixOS 版本标签，例如 "27.05 (Axolotl)"
      pretty=$(
        . /etc/os-release 2>/dev/null || true
        printf '%s' "''${VERSION:-}"
      )
      sudo mkdir -p "$BASE/gen-$gen" "$ENTRY_DIR"
      sudo cp "$REPO/result/dinit/bzImage" "$REPO/result/dinit/initrd" "$BASE/gen-$gen/"
      if [ -f "$REPO/result/dinit/uki.efi" ]; then
        sudo cp "$REPO/result/dinit/uki.efi" "$BASE/gen-$gen/uki.efi"
      fi
      tmp=$(mktemp)
      # 布局与 NixOS 的 systemd-boot 构建器相同：title 携带
      # generation 和构建日期，`version` 是纯 generation 编号，
      # `options` 以 init= 开头，`sort-key` 把各 generation 分组，
      # 使 systemd-boot 只显示最新的一个（version 高的排前面）。
      if [ "$prefer" = "uki" ] && [ -f "$REPO/result/dinit/uki.efi" ]; then
        {
          if [ -n "$pretty" ]; then
            echo "title NixOS (Generation $gen dinit UKI $pretty, built on $built)"
          else
            echo "title NixOS (Generation $gen dinit UKI, built on $built)"
          fi
          echo "version $gen"
          echo "efi /dinit/gen-$gen/uki.efi"
          [ -z "$machine_id" ] || echo "machine-id $machine_id"
          echo "sort-key nixos-dinit"
        } >"$tmp"
        sudo cp "$tmp" "$ENTRY_DIR/dinit-uki-gen-$gen.conf"
        rm -f "$tmp"
        sudo rm -f "$ENTRY_DIR/dinit-gen-$gen.conf"
        set_loader_default "$gen" "dinit-uki-gen-$gen.conf"
      else
        {
          if [ -n "$pretty" ]; then
            echo "title NixOS (Generation $gen dinit $pretty, built on $built)"
          else
            echo "title NixOS (Generation $gen dinit, built on $built)"
          fi
          echo "version $gen"
          echo "linux /dinit/gen-$gen/bzImage"
          echo "initrd /dinit/gen-$gen/initrd"
          echo "options init=$tl/init console=tty0 loglevel=4"
          [ -z "$machine_id" ] || echo "machine-id $machine_id"
          echo "sort-key nixos-dinit"
        } >"$tmp"
        sudo cp "$tmp" "$ENTRY_DIR/dinit-gen-$gen.conf"
        rm -f "$tmp"
        sudo rm -f "$ENTRY_DIR/dinit-uki-gen-$gen.conf"
        set_loader_default "$gen"
      fi
    }

    prune() {
      max=$1
      keep_from=$((max - KEEP + 1))
      [ -f "$HISTORY" ] || return 0
      old=$(awk -F'|' -v k="$keep_from" 'NF >= 4 && ($2 + 0) < k { print $2 }' "$HISTORY" | sort -n -u)
      for g in $old; do
        # 删除两种 entry 变体（classic 和 UKI）以及该 generation 的
        # kernel/initrd 目录
        sudo rm -f "$ENTRY_DIR/dinit-gen-$g.conf" "$ENTRY_DIR/dinit-uki-gen-$g.conf"
        sudo rm -rf "$BASE/gen-$g"
      done
    }

    install_boot() {
      prefer="''${1:-classic}"
      bootfiles=$(readlink -f "$REPO/result")
      [ -d "$bootfiles/dinit" ] || die "result 不是启动文件构建产物"
      tl=$(toplevel_of)
      [ -n "$tl" ] || die "无法从启动项里读出 toplevel"
      gen=$(( $(max_gen) + 1 ))
      set_entry "$gen" "$tl" "$prefer"
      sudo nix-env -p "$SYSTEM_PROFILE" --set "$tl"
      sudo mkdir -p /nix/var/nix/nrs
      sudo ln -sfn "$bootfiles" /nix/var/nix/gcroots/nrs-bootfiles
      echo "$(date +%s)|$gen|$tl|$bootfiles" | sudo tee -a "$HISTORY" >/dev/null
      prune "$gen"
      echo "nrs: 已安装 generation $gen（$tl）"
    }

    restart_changed() {
      old_etc=$1
      new_etc=$2
      changed=""
      newboot=""
      removed=""
      for f in "$new_etc"/*; do
        [ -f "$f" ] || continue
        n=$(basename "$f")
        if [ ! -f "$old_etc/$n" ]; then
          if [ -L "$new_etc/boot.d/$n" ]; then newboot="$newboot $n"; fi
        elif ! cmp -s "$f" "$old_etc/$n"; then
          changed="$changed $n"
        fi
      done
      for f in "$old_etc"/boot.d/*; do
        n=$(basename "$f")
        [ -f "$new_etc/$n" ] || removed="$removed $n"
      done
      for n in $removed; do
        echo "nrs: 停止已移除的服务 $n"
        sudo dinitctl stop "$n" >/dev/null 2>&1 || true
      done
      for n in $newboot; do
        echo "nrs: 启动新服务 $n"
        sudo dinitctl start "$n" >/dev/null 2>&1 || true
      done
      protected=" dbusd elogind polkitd turnstiled greetd udevd NetworkManager accounts-daemon "
      for n in $changed; do
        case "$protected" in
          *" $n "*) echo "nrs: $n 有变化；保持运行（重启后生效）" ;;
          *)
            sudo dinitctl reload "$n" >/dev/null 2>&1 || true
            if sudo dinitctl is-started "$n" >/dev/null 2>&1; then
              echo "nrs: 重启 $n"
              sudo dinitctl restart "$n" >/dev/null 2>&1 || echo "nrs: 无法重启 $n" >&2
            fi
            ;;
        esac
      done
    }

    do_switch() {
      do_build "$@"
      install_boot
      tl=$(toplevel_of)
      old_etc=$(readlink -f /etc/dinit.d 2>/dev/null || true)
      echo "nrs: 正在对 $tl 执行 activation"
      sudo "$tl/activate"
      sudo ln -sfn "$tl" /run/current-system
      new_etc=$(readlink -f /etc/dinit.d 2>/dev/null || true)
      if [ -n "$old_etc" ] && [ -n "$new_etc" ] && [ "$old_etc" != "$new_etc" ]; then
        restart_changed "$old_etc" "$new_etc"
      fi
      echo "nrs: 已切换到 $tl"
      echo "nrs: 内核/initrd 重启后生效；会话服务需要重新登录"
    }

    do_list() {
      if [ -f "$HISTORY" ]; then
        while IFS='|' read -r ts gen tl bf; do
          [ -n "$gen" ] || continue
          printf '%3s  %s  %s\n' "$gen" "$(date -d "@$ts" '+%Y-%m-%d %H:%M')" "$tl"
        done <"$HISTORY"
      else
        echo "(nothing installed by nrs yet)"
      fi
      if sudo test -f "$LOADER_CONF"; then
        echo "loader default: $(sudo sed -n 's/^default[[:space:]]*//p' "$LOADER_CONF")"
      fi
    }

    do_rollback() {
      [ -f "$HISTORY" ] || die "没有历史记录"
      gen=$(awk -F'|' 'NF >= 4 { print $2 }' "$HISTORY" | uniq | tail -n 2 | head -n 1)
      [ -n "$gen" ] || die "没有上一代"
      line=$(awk -F'|' -v g="$gen" 'NF >= 4 && $2 == g { print; exit }' "$HISTORY")
      IFS='|' read -r ts gen tl bf <<<"$line"
      sudo test -f "$ENTRY_DIR/dinit-gen-$gen.conf" || die "generation $gen 已被清理"
      set_loader_default "$gen"
      sudo nix-env -p "$SYSTEM_PROFILE" --set "$tl"
      echo "nrs: loader 默认项现在是 generation $gen（$tl）；重启后生效"
    }

    cmd=""
    if [ $# -gt 0 ]; then
      cmd=$1
      shift
    fi
    [ -n "$cmd" ] || cmd=boot
    case "$cmd" in
      build) do_build "$@" ;;
      boot) do_build "$@"; install_boot classic ;;
      boot-uki) do_build "$@"; install_boot uki ;;
      switch) do_switch "$@" ;;
      list) do_list ;;
      rollback) do_rollback ;;
      help | -h | --help) usage ;;
      *) usage; exit 1 ;;
    esac
  '';
  # rime-ice 必须以*共享*数据目录的形式对 librime 可见，否则
  # 部署时只会看到空的用户目录，并报错 "missing input
  # schema: rime_ice"。

in
{
  _module.args = {
    inherit nrs;
  };

  environment.systemPackages = [ nrs ];
}
