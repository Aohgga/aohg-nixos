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
      desc = "更新 .tack 里钉住的依赖";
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
  # nrs update 依赖 tack；装在系统里也方便直接跑 tack 命令和它的补全。
  # 用仓库钉住的 nixpkgs 里的版本，而不是 `nix run nixpkgs#tack`：flake registry
  # 的 nixpkgs 更新滞后，那里可能是读不了当前 .tack 格式的旧版本。
  programs.tack.enable = true;

  environment.systemPackages = [
    pkgs.nix-output-monitor

    # fish 的 vendor 补全目录在系统 profile 下，放这里就不必再写一份 home 模块。
    (pkgs.writeTextDir "share/fish/vendor_completions.d/nrs.fish" (fishCompletions + "\n"))

    # nrs [操作] [额外参数...]：把 nixos-rebuild 的日志交给 nom 渲染
    (pkgs.writeShellApplication {
      name = "nrs";
      runtimeInputs = [
        pkgs.nix-output-monitor
        pkgs.tack
      ];
      text = ''
        dir="''${NRS_DIR:-''$HOME/.config/aohg-nixos}"
        host="''${NRS_HOST:-$(hostname)}"
        nom_on="''${NRS_NOM:-1}"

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
            # tack 是维护工具，用 registry 里最新的（仓库钉的 nixpkgs 里只有 0.1.1，
            # 读不了现在的 .tack 格式）。TACK_NIX_CONF_TOKENS 让它复用 nix.conf 里的
            # GitHub token（agenix 解出来的 /run/agenix/github-token）。
            (cd "$dir" && TACK_NIX_CONF_TOKENS=1 nix run nixpkgs#tack -- update)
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
