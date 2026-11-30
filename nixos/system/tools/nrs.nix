{ lib, pkgs, ... }:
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
      desc = "只检查并更新本地包（glide/go-musicfox/helium/zen-browser）";
    }
    {
      name = "check";
      desc = "检查配置能否求值";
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
        pkgs.git
        pkgs.nix-output-monitor
        pkgs.nix-update
        pkgs.tack
      ];
      text = ''
        dir="''${NRS_DIR:-''$HOME/.config/aohg-nixos}"
        host="''${NRS_HOST:-$(hostname)}"
        nom_on="''${NRS_NOM:-1}"

        # 只有这四个包跟上游版本走，其余本地包按需手动改。
        local_pkgs=(glide go-musicfox helium zen-browser)

        bump_pkgs() {
          local fail=0 changed=0 p out ver
          echo "── 本地包 ──"
          for p in "$@"; do
            if ! out=$(cd "$dir" && nix-update --quiet -f scripts/update-pkgs.nix "$p" 2>&1); then
              echo "[✗] $p 更新失败" >&2
              printf '%s\n' "$out" | sed 's/^/    /' >&2
              fail=1
            elif ver=$(printf '%s\n' "$out" | sed -n 's/^Not updating version, already //p') && [ -n "$ver" ]; then
              echo "[✓] $p $ver（最新）"
            elif ver=$(printf '%s\n' "$out" | sed -n 's/^Update \(.*\) in .*/\1/p') && [ -n "$ver" ]; then
              echo "[↑] $p ''${ver/ -> / → }"
              changed=1
            else
              echo "[?] $p 结果无法识别" >&2
              printf '%s\n' "$out" | sed 's/^/    /' >&2
            fi
          done
          if [ "$changed" = 1 ]; then
            (cd "$dir" && git --no-pager diff --stat)
          fi
          return "$fail"
        }

        usage() {
          cat <<'EOF'
        用法: nrs [操作] [额外参数...]

        操作:
        ${usageBlock}

        环境变量:
          NRS_DIR       配置目录，默认 $HOME/.config/aohg-nixos
          NRS_HOST      主机名，默认当前 hostname
          NRS_NOM=0     关闭 nom 的输出渲染

        示例:
          nrs                    # 切换
          nrs boot               # 下次启动生效
          nrs build --print-out-paths
          nrs update             # 更新依赖
          nrs bump               # 只检查本地包
          nrs bump helium        # 只更新一个包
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
            (cd "$dir" && TACK_NIX_CONF_TOKENS=1 tack update)
            bump_pkgs "''${local_pkgs[@]}"
            ;;
          bump)
            if [ "$#" -gt 0 ]; then
              bump_pkgs "$@"
            else
              bump_pkgs "''${local_pkgs[@]}"
            fi
            ;;
          check)
            (cd "$dir" && nix-instantiate default.nix \
              -A "nixosConfigurations.$host.config.system.build.toplevel" >/dev/null)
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
    complete -W "${subcommands}" nrs
  '';
}
