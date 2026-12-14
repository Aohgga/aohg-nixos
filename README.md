# aohg-nixos

Legion 与 Mech 两台机器的 NixOS 配置，仓库同时保存两套自包含、都可以日常使用的配置树：

| 目录 | 系统实现 | 入口 |
|---|---|---|
| `systemd/` | systemd 版（dinit 迁移前的配置） | `cd systemd` 后用 `default.nix` |
| `dinit/` | dinit 版（PID 1 是 dinit，不用 systemd） | `cd dinit` 后用 `default.nix` |

每棵子树都是完整仓库：`default.nix`、`outputs.nix`、`.tack/` 依赖锁定、
`secrets/` agenix 密文、`pkgs/`、`scripts/`，以及各自的 README、AGENTS；`dinit/`
另有 STATUS。
构建、安装和验证都要进入对应目录执行；根目录不放配置入口。

两套配置现在都可以日用：当前 Mech 运行 dinit 版（`/proc/1/comm` = `dinit`），
systemd 版保留为另一套完整实现和回退选择。改动仍按子树分别进行，互不同步复制。

持久化由各自的应用/系统模块通过 `aohg.persistence.*` 登记，位置以模块内的声明为准
（详见各子树的 AGENTS.md 和 README.md）。

`dinit/` 的 `framework/`、`local/` 只定义模块和默认关闭的开关；运行时程序、服务和
用户会话的顶层启用在 `dinit/config/startup/` 中声明，host/profile 入口只 import
对应清单。

根目录只保留仓库级文件：

- `.github/`：CI 工作流，分别对两棵树求值；dinit 额外构建发布产物、求值框架测试并检查
  shell 脚本语法，可选的 QEMU job 在带 KVM 的自托管 runner 上运行
- `.dsh/`：本地 agent 规则
- `.gitignore`：忽略规则（`result`、`result-*` 对子目录同样生效）
- `README.md`、`STATUS.md`、`CHANGES.md`、`AGENTS.md`：仓库级说明与状态

## 构建

```sh
# systemd 版
cd systemd
nix build -f default.nix nixosConfigurations.Legion.config.system.build.toplevel

# dinit 版
cd dinit
nix-build default.nix -A nixosConfigurations.Legion.config.system.build.toplevel -o result-sys
./result-sys/sw/bin/nrs boot
```

各套的完整说明、安装方式和修改规则见目录内的 README.md、AGENTS.md；当前状态见
STATUS.md。
