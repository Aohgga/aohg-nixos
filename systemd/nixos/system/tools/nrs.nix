{ config, lib, pkgs, ... }:
let
  # 子命令的唯一来源：usage、bash 补全、fish 补全都由它生成
  ops = [
    {
      name = "switch";
      desc = "构建并切换到新配置（默认）";
    }
    {
      name = "boot";
      desc = "构建并设为下次启动";
    }
    {
      name = "test";
      desc = "构建并临时激活";
    }
    {
      name = "build";
      desc = "只构建";
    }
    {
      name = "dry-activate";
      desc = "只模拟激活";
    }
    {
      name = "update";
      desc = "更新 .tack 依赖和四个本地包";
    }
    {
      name = "bump";
      desc = "只检查并更新 pkgs/updatable.txt 里的本地包";
    }
    {
      name = "check";
      desc = "检查配置能否求值";
    }
    {
      name = "verify";
      desc = "激活后自检（hjem 链接、持久化、单元等）";
    }
    {
      name = "diff";
      desc = "构建新系统并对比当前系统的包变化";
    }
    {
      name = "rollback";
      desc = "回滚到上一代";
    }
    {
      name = "generations";
      desc = "列出系统代际";
    }
    {
      name = "gc";
      desc = "清理旧代际与 store";
    }
    {
      name = "doctor";
      desc = "检查环境前置条件（secrets、挂载、磁盘、代理）";
    }
    {
      name = "help";
      desc = "显示本帮助";
    }
  ];

  # 名字列宽 14，与原来的 usage 对齐一致
  usageLine = o: "  ${o.name}${lib.strings.replicate (14 - builtins.stringLength o.name) " "}${o.desc}";
  usageBlock = builtins.concatStringsSep "\n" (map usageLine ops);

  subcommands = builtins.concatStringsSep " " (map (o: o.name) ops);
  fishCompletions = builtins.concatStringsSep "\n" (
    map (o: "complete -c nrs -f -n '__fish_use_subcommand' -a ${o.name} -d '${o.desc}'") ops
    ++ [
      "complete -c nrs -f -n '__fish_seen_subcommand_from bump' -a '(grep -v \"^#\" \"$HOME/.config/aohg-nixos/systemd/pkgs/updatable.txt\" 2>/dev/null)'"
    ]
  );
in
{
  # nrs update 直接用这里装的 tack（版本随钉住的 nixpkgs 走，可复现），
  # 装在系统里也方便在命令行跑 tack 和它的补全。
  programs.tack.enable = true;

  environment.systemPackages = [
    pkgs.nix-output-monitor

    # fish 的 vendor 补全目录在系统 profile 下，放这里就不必再写一份 home 模块。
    (pkgs.writeTextDir "share/fish/vendor_completions.d/nrs.fish" (fishCompletions + "\n"))

    # nrs [操作] [额外参数...]：把 nixos-rebuild 的日志交给 nom 渲染
    (pkgs.writeShellApplication {
      name = "nrs";
      runtimeInputs = [
        pkgs.coreutils
        pkgs.git
        pkgs.gnugrep
        pkgs.nix
        pkgs.nix-output-monitor
        pkgs.nix-update
        pkgs.tack
      ];
      text = ''
        dir="''${NRS_DIR:-''$HOME/.config/aohg-nixos/systemd}"
        host="''${NRS_HOST:-$(hostname)}"
        nom_on="''${NRS_NOM:-1}"

        # 需要跟上游版本走的包列在 pkgs/updatable.txt，运行时读取，改列表不用重建 nrs。
        updatable_pkgs_file="$dir/pkgs/updatable.txt"
        local_pkgs=()
        BUMP_CHANGED=0
        BUMP_SHOW_HEADER=0

        load_updatable_pkgs() {
          if [ ! -r "$updatable_pkgs_file" ]; then
            echo "nrs: 读不到 $updatable_pkgs_file" >&2
            return 1
          fi
          mapfile -t local_pkgs < <(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$updatable_pkgs_file")
          if [ "''${#local_pkgs[@]}" -eq 0 ]; then
            echo "nrs: $updatable_pkgs_file 里没有包名" >&2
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
              echo "[?] $p 结果无法识别" >&2
              printf '%s\n' "$out" | sed 's/^/    /' >&2
            fi
          done
          if [ "''${#updated[@]}" -gt 0 ]; then
            echo "── 依赖检测（只求值，不构建）──"
            for p in "''${updated[@]}"; do
              if out=$(cd "$dir" && nix-instantiate scripts/update-pkgs.nix -A "$p" 2>&1); then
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

        check_config() {
          (cd "$dir" && nix-instantiate default.nix \
            -A "nixosConfigurations.$host.config.system.build.toplevel" >/dev/null)
        }

        doctor() {
          local fail=0 h m use root
          echo "── 环境 ──"
          if [ -d "$dir" ]; then
            echo "[✓] 配置目录 $dir"
          else
            echo "[✗] 配置目录不存在：$dir" >&2
            fail=1
          fi
          h=$(hostname)
          if [ "$h" = "$host" ]; then
            echo "[✓] 主机 $h"
          else
            echo "[✗] 当前主机 $h 与目标 $host 不一致" >&2
            fail=1
          fi
          if [ -n "$(git -C "$dir" status --porcelain 2>/dev/null)" ]; then
            echo "[!] git 工作区有未提交改动"
          else
            echo "[✓] git 工作区干净"
          fi
          for m in /nix /; do
            use=$(df -P "$m" 2>/dev/null | sed -n '2s/.* \([0-9]\+\)%.*/\1/p')
            if [ -n "$use" ] && [ "$use" -lt 90 ]; then
              echo "[✓] $m 使用率 $use%"
            else
              echo "[!] $m 使用率 ''${use:-?}%"
            fi
          done
          for s in github-token mihomo-config user-password; do
            if [ -r "/run/agenix/$s" ]; then
              echo "[✓] secret $s 可读"
            elif [ "$s" = github-token ]; then
              echo "[!] secret $s 不可读（系统未激活？）"
            fi
          done
          root=/persistent
          if [ "$h" = Mech ]; then root=/persist-home; fi
          if grep -q " $root " /proc/mounts 2>/dev/null; then
            echo "[✓] 持久化根 $root 已挂载"
          else
            echo "[!] 持久化根 $root 未挂载"
          fi
          if grep -q ':1ED2 ' /proc/net/tcp 2>/dev/null; then
            echo "[✓] 代理 127.0.0.1:7890 在监听"
          else
            echo "[!] 代理 127.0.0.1:7890 未监听"
          fi
          return "$fail"
        }

        usage() {
          cat <<'EOF'
        用法: nrs [操作] [额外参数...]

        操作:
        ${usageBlock}

        环境变量:
          NRS_DIR       配置目录，默认 $HOME/.config/aohg-nixos/systemd
          NRS_HOST      主机名，默认当前 hostname
          NRS_NOM=0     关闭 nom 的输出渲染

        示例:
          nrs                    # 切换
          nrs boot               # 下次启动生效
          nrs build --print-out-paths
          nrs update             # 更新依赖和本地包
          nrs bump               # 只检查本地包
          nrs bump helium        # 只更新一个包
          nrs verify             # 切换后自检
          nrs diff               # 预览包变化
          nrs doctor             # 检查环境
        EOF
        }

        op="''${1:-switch}"
        if [ "$#" -gt 0 ]; then
          shift
        fi

        case "$op" in
          switch|boot|test|build|dry-activate)
            # 先单独认证：密码提示不能被后面的管道吞掉
            sudo -v
            if [ "$nom_on" = "0" ]; then
              sudo nixos-rebuild "$op" --file "$dir/default.nix" \
                --attr "nixosConfigurations.$host" "$@"
            else
              sudo nixos-rebuild "$op" --file "$dir/default.nix" \
                --attr "nixosConfigurations.$host" \
                --log-format internal-json "$@" 2>&1 | nom --json
            fi
            ;;
          update)
            # 用 runtimeInputs 里的 tack（钉住的 nixpkgs 已带 2.0.0），不再走
            # nix run nixpkgs#tack 的 registry 版本。TACK_NIX_CONF_TOKENS 复用
            # nix.conf 里的 GitHub token（agenix 解出来的 /run/agenix/github-token）。
            rc=0
            (cd "$dir" && TACK_NIX_CONF_TOKENS=1 tack update) || rc=1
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
            [ "$rc" = 0 ]
            ;;
          bump)
            rc=0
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
            [ "$rc" = 0 ]
            ;;
          check)
            check_config
            ;;
          verify)
            bash "$dir/scripts/verify.sh" "$@"
            ;;
          diff)
            new=$(cd "$dir" && nix build -f default.nix \
              "nixosConfigurations.$host.config.system.build.toplevel" \
              --no-link --print-out-paths)
            nix store diff-closures "$(readlink -f /run/current-system)" "$new"
            ;;
          doctor)
            doctor
            ;;
          rollback)
            sudo -v
            if [ "$nom_on" = "0" ]; then
              sudo nixos-rebuild switch --rollback "$@"
            else
              sudo nixos-rebuild switch --rollback --log-format internal-json "$@" 2>&1 | nom --json
            fi
            ;;
          generations)
            nixos-rebuild list-generations "$@"
            ;;
          gc)
            sudo -v
            sudo nix-env --delete-generations +5 -p /nix/var/nix/profiles/system
            sudo nix-collect-garbage --delete-older-than 14d
            nixos-rebuild list-generations
            ;;
          version|--version|-V)
            echo "nrs $(git -C "$dir" rev-parse --short HEAD 2>/dev/null || echo unknown) ($dir)"
            ;;
          help|-h|--help)
            usage
            ;;
          *)
            echo "nrs: 未知操作 '$op'" >&2
            usage >&2
            exit 2
            ;;
        esac
      '';
    })
  ];

  programs.bash.interactiveShellInit = ''
    _nrs_complete() {
      local cur="''${COMP_WORDS[COMP_CWORD]}"
      if [ "$COMP_CWORD" -eq 1 ]; then
        COMPREPLY=($(compgen -W "${subcommands}" -- "$cur"))
      elif [ "''${COMP_WORDS[1]}" = "bump" ]; then
        local file="''${NRS_DIR:-$HOME/.config/aohg-nixos/systemd}/pkgs/updatable.txt"
        if [ -r "$file" ]; then
          COMPREPLY=($(compgen -W "$(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$file")" -- "$cur"))
        fi
      fi
    }
    complete -F _nrs_complete nrs
  '';

  aohg.persistence.home.directories = [
    ".config/aohg-nixos"
  ];
}
