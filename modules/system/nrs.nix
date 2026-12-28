# nrs：dinit 系统的统一系统维护命令。
#
# 没有 live switch。`switch` = 构建 + 运行 activate + 重载用户 dinit 服务 +
# 重启有变化的系统服务 + 健康检查通过后提交 loader 默认项；内核/initrd
# 仍然要重启才能生效。
{ lib, pkgs, ... }:
let
  # dinit 没有全局 reload；逐服务 reload 当前活跃用户实例已加载的定义，
  # 并显式重启 Noctalia。task 名以 home-activate- 开头，nrs switch 的
  # activate_home_tasks 会在 /run/current-system 切换和 home 文件部署后
  # 执行它；boot 时该 task 也会启动，但没有用户会话时直接跳过。
  # restart_changed 会跳过 home-activate-*，因此首次安装时不会重复执行。
  reloadUserServices = pkgs.writeShellScript "reload-dinit-user-services" ''
    set -eu
    dinitctl=${pkgs.dinit}/bin/dinitctl
    setpriv=${lib.getExe' pkgs.util-linux "setpriv"}
    env_cmd=${pkgs.coreutils}/bin/env

    for runtime in /run/user/[0-9]*; do
      [ -S "$runtime/dinitctl" ] || continue
      uid=''${runtime##*/}
      user=
      gid=
      home=
      while IFS=: read -r name _ uid_field gid_field _ home_field _; do
        if [ "$uid_field" = "$uid" ]; then
          user=$name
          gid=$gid_field
          home=$home_field
          break
        fi
      done < /etc/passwd
      [ -n "$user" ] || continue

      run_as_user() {
        "$setpriv" --reuid="$uid" --regid="$gid" --init-groups -- \
          "$env_cmd" -i \
          HOME="$home" USER="$user" LOGNAME="$user" XDG_RUNTIME_DIR="$runtime" \
          "$@"
      }

      services=$(run_as_user "$dinitctl" --user list 2>/dev/null || true)
      [ -n "$services" ] || continue
      while IFS= read -r line; do
        service=''${line##*] }
        service=''${service%% *}
        [ -n "$service" ] || continue
        run_as_user "$dinitctl" --user reload "$service" >/dev/null 2>&1 || true
      done <<< "$services"

      # dinit reload 只更新定义，不重启进程；Noctalia 需要显式重启。
      if run_as_user "$dinitctl" --user is-started noctalia >/dev/null 2>&1; then
        run_as_user "$dinitctl" --user restart noctalia >/dev/null 2>&1 || true
      fi
    done
    exit 0
  '';

  nrs = pkgs.writeShellScriptBin "nrs" (
    lib.replaceStrings
      [
        "#!/usr/bin/env bash\n"
        "@USAGE@"
        "@FLOCK@"
        "@CURL@"
        "@JQ@"
        "@TAR@"
        "@XARGS@"
        "@FETCH_TOOLS@"
      ]
      [
        ""
        usageBlock
        "${pkgs.util-linux}/bin/flock"
        "${pkgs.curl}/bin/curl"
        "${pkgs.jq}/bin/jq"
        "${pkgs.gnutar}/bin/tar"
        "${pkgs.findutils}/bin/xargs"
        "${pkgs.gzip}/bin:${pkgs.xz}/bin:${pkgs.bzip2}/bin:${pkgs.zstd}/bin"
      ]
      (builtins.readFile ../../scripts/nrs.sh.in)
  );

  # 子命令的唯一来源：usage、bash 补全和 fish 补全都由它生成。
  ops = [
    {
      name = "build";
      desc = "只构建启动文件";
    }
    {
      name = "boot";
      desc = "构建并安装为新的启动项";
    }
    {
      name = "switch";
      desc = "构建 + 激活 + 重载用户 dinit 服务/Noctalia + 健康检查后提交启动项（默认）";
    }
    {
      name = "plan";
      desc = "构建并预览 switch 的服务启停/重启计划（不激活）";
    }
    {
      name = "list";
      desc = "列出已安装的 generation 与 loader 默认项";
    }
    {
      name = "rollback";
      desc = "把 loader 指回上一代";
    }
    {
      name = "generations";
      desc = "列出 nrs 历史和 system profile 代际";
    }
    {
      name = "diff";
      desc = "构建新系统并对比当前系统的包变化";
    }
    {
      name = "check";
      desc = "只求值配置（不构建）";
    }
    {
      name = "fetch";
      desc = "断点续传预下载构建所需的固定输出";
    }
    {
      name = "verify";
      desc = "装机后自检（aohg.home、持久化、服务等）";
    }
    {
      name = "update";
      desc = "npins update + 更新本地包";
    }
    {
      name = "bump";
      desc = "只更新 pkgs/updatable.txt 里的本地包";
    }
    {
      name = "gc";
      desc = "清理旧代际与 store";
    }
    {
      name = "doctor";
      desc = "检查环境前置条件（/boot、secrets、挂载、代理）";
    }
    {
      name = "version";
      desc = "显示 nrs 版本";
    }
    {
      name = "help";
      desc = "显示本帮助";
    }
  ];

  maxNameWidth = lib.foldl' (m: o: lib.max m (builtins.stringLength o.name)) 0 ops;
  usageLine =
    o:
    "    ${o.name}${
          lib.strings.replicate (maxNameWidth - builtins.stringLength o.name + 2) " "
        }${o.desc}";
  usageBlock = builtins.concatStringsSep "\n" (map usageLine ops);

  subcommands = builtins.concatStringsSep " " (map (o: o.name) ops);

  fishCompletions = builtins.concatStringsSep "\n" (
    map (o: "complete -c nrs -f -n '__fish_use_subcommand' -a ${o.name} -d '${o.desc}'") ops
    ++ [
      "complete -c nrs -f -n '__fish_seen_subcommand_from bump' -a '(sed -e \"s/#.*//\" -e \"/^[[:space:]]*\\$/d\" \"$NRS_DIR/../pkgs/updatable.txt\" \"$REPO/../pkgs/updatable.txt\" \"$HOME/.config/aohg-nixos/pkgs/updatable.txt\" 2>/dev/null | awk \"NF { print \\$1 }\")'"
      "complete -c nrs -f -n '__fish_seen_subcommand_from rollback' -a '(cat /nix/var/nix/nrs/history 2>/dev/null | cut -d\"|\" -f2)'"
    ]
  );

  bashCompletions = ''
    _nrs_complete() {
      local cur="''${COMP_WORDS[COMP_CWORD]}"
      if [ "$COMP_CWORD" -eq 1 ]; then
        COMPREPLY=($(compgen -W "${subcommands}" -- "$cur"))
      elif [ "''${COMP_WORDS[1]}" = "bump" ]; then
        local file="''${NRS_DIR:-''${REPO:-$HOME/.config/aohg-nixos/dinit}}/../pkgs/updatable.txt"
        if [ -r "$file" ]; then
          COMPREPLY=($(compgen -W "$(sed -e 's/#.*//' "$file" | awk 'NF { print $1 }')" -- "$cur"))
        fi
      elif [ "''${COMP_WORDS[1]}" = "rollback" ]; then
        COMPREPLY=($(compgen -W "$(cut -d'|' -f2 /nix/var/nix/nrs/history 2>/dev/null)" -- "$cur"))
      fi
    }
    complete -F _nrs_complete nrs
  '';

in
{
  environment.systemPackages = [
    nrs
    pkgs.nix-output-monitor
    pkgs.nix-update
    pkgs.npins

    # fish 的 vendor 补全目录在系统 profile 下，放这里就不必再写一份 home 模块。
    (pkgs.writeTextDir "share/fish/vendor_completions.d/nrs.fish" (fishCompletions + "\n"))

    # bash 补全放进系统 profile 的 share/bash-completion/completions；
    # 这个 dinit 框架没有 `programs.bash` 模块，装了 bash-completion 时
    # 会自动被读到，不装也无害。
    (pkgs.writeTextDir "share/bash-completion/completions/nrs" bashCompletions)
  ];

  # 否则 writeTextDir 里的 share/bash-completion 不会被链接进 system profile。
  environment.pathsToLink = [ "/share/bash-completion" ];

  dinit.tasks.home-activate-switch-user-services = {
    command = "${reloadUserServices}";
    depends-on = [ "local-fs" ];
    "log-type" = "buffer";
  };
}
