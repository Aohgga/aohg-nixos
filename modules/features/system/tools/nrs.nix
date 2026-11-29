{ den, lib, ... }:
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
      desc = "更新 flake.lock";
    }
    {
      name = "check";
      desc = "检查配置能否求值";
    }
    {
      name = "write-flake";
      desc = "从模块重新生成 flake.nix";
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
  den.aspects.nrs = {
    nixos = { pkgs, ... }: {
      environment.systemPackages = [
        pkgs.nix-output-monitor

        # nrs [操作] [额外参数...]：把 nixos-rebuild 的日志交给 nom 渲染
        (pkgs.writeShellApplication {
          name = "nrs";
          runtimeInputs = [ pkgs.nix-output-monitor ];
          text = ''
            flake="''${NRS_FLAKE:-''$HOME/.config/aohg-nixos}"
            host="''${NRS_HOST:-$(hostname)}"
            nom_on="''${NRS_NOM:-1}"

            usage() {
              cat <<'EOF'
            用法: nrs [操作] [额外参数...]

            操作:
            ${usageBlock}

            环境变量:
              NRS_FLAKE     配置目录，默认 $HOME/.config/aohg-nixos
              NRS_HOST      主机名，默认当前 hostname
              NRS_NOM=0     关闭 nom 的输出渲染

            示例:
              nrs                    # 切换
              nrs boot               # 下次启动生效
              nrs build --print-out-paths
              nrs update             # 更新依赖
              nrs write-flake        # 改了 flake-file.inputs 后重新生成 flake.nix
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
                  sudo nixos-rebuild "$op" --flake "$flake#$host" "$@"
                else
                  sudo nixos-rebuild "$op" --flake "$flake#$host" \
                    --log-format internal-json "$@" 2>&1 | nom --json
                fi
                ;;
              update)
                (cd "$flake" && nix flake update)
                ;;
              check)
                (cd "$flake" && nix flake check --no-write-lock-file)
                ;;
              write-flake)
                # 写回 flake 目录，不管当前在哪个目录
                (cd "$flake" && nix run .#write-flake)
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
    };
    homeManager = {
      xdg.dataFile."fish/vendor_completions.d/nrs.fish".text = fishCompletions + "\n";
    };
  };
}
