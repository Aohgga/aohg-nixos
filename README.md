# aohg-nixos

Legion 与 Mech 两台机器的 NixOS 配置，仓库同时保存两套自包含的配置树：

| 目录 | 系统实现 | 入口 |
|---|---|---|
| `systemd/` | systemd 版（dinit 迁移前的配置） | `cd systemd` 后用 `default.nix` |
| `dinit/` | dinit 版，**实验性**：PID 1 不用 systemd | `cd dinit` 后用 `default.nix` |

每棵子树都是完整仓库：`default.nix`、`outputs.nix`、`.tack/` 依赖锁定、
`secrets/` agenix 密文、`pkgs/`、`scripts/`，以及各自的 README、AGENTS、STATUS。
构建、安装和验证都要进入对应目录执行；根目录不放配置入口。

`dinit/` 是实验性方案，不用于日常系统；日常使用 `systemd/`。

根目录只保留仓库级文件：

- `.github/`：CI 工作流（目前仍按根入口写，拆分后需要按两套目录调整）
- `.dsh/`：本地 agent 规则
- `.gitignore`：忽略规则（`result`、`result-*` 对子目录同样生效）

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
