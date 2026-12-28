# aohg-nixos

Legion、Mech 与 TB321FU 平板的 dinit NixOS 配置。仓库只保留 dinit 实现。

## 结构

- `system/`：构建入口（`default.nix`、`outputs.nix`）、system profile 构建器（`profiles/system.nix`）和 dinit 基座 `framework/`。
- `hosts/<Host>/`：主机入口（`default.nix`）；声明配置按 `apps/`、`desktop/`、`system/`、`hardware/` 分类。
- `config/`：共享声明配置，按 `apps/`、`desktop/`、`system/` 分类。
- `modules/`：共享模块定义；TB321FU 专属模块在 `modules/tb321fu/`。
- `pkgs/`：本地包定义、包补丁和 overlay；`scripts/`：nrs、检查、验证和包更新脚本。
- `secrets/`、`resources/`、`npins/`、`agenix-rules.nix`：密文、静态资源和依赖锁定。

硬件相关的声明放在主机的 `hardware/`，字体配置保留在主机；主题及其他能通用的配置放在 `config/` 或 `modules/`。`hosts/`、`config/` 只放声明配置，模块定义放 `modules/`，包定义放 `pkgs/`。TB321FU 的设备层来自 `tb321fu-nixos` flake 输入。持久化通过 `aohg.persistence.*` 在 `config/` 或 `hosts/` 中声明。

## 构建

```sh
cd system

nix-instantiate default.nix -A nixosConfigurations.Legion.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.Mech.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.tb321fu.config.system.build.toplevel
```

TB321FU 是 aarch64 主机。在 x86_64 上可以求值；构建它的 `bootFiles` 需要 aarch64 builder 或 qemu-user。

## 维护命令

系统安装的 `nrs` 是唯一维护命令：

```sh
nrs switch
nrs boot
nrs build
nrs plan
nrs list
nrs rollback
nrs verify
nrs update
nrs bump <pkg>
```

`nrs switch` 会重载活跃用户的 dinit 服务并重启 Noctalia；它仍是非原子热切换，完整原子更新使用 `nrs boot` + 重启。nrs 的源码在 `scripts/nrs.sh.in`。

新安装的启动项 generation 使用 NixOS system profile 的世代号；旧的 nrs 独立编号条目会按安装顺序保留并逐步退出。

## 文档

主要文档位于 `docs/` 单层目录，框架说明在 `system/framework/`：

- [docs/README.md](docs/README.md)：架构、目录职责、构建、nrs 和运行机制。
- [docs/AGENTS.md](docs/AGENTS.md)：修改规则和边界。
- [docs/STATUS.md](docs/STATUS.md)：当前状态与待处理项。
- [docs/atomic-updates.md](docs/atomic-updates.md)：原子更新边界。
- [docs/upgrades.md](docs/upgrades.md)：依赖和本地包升级。
- [docs/migration-systemd-to-dinit.md](docs/migration-systemd-to-dinit.md)：迁移历史。
- [docs/chimera-comparison.md](docs/chimera-comparison.md)：与 dinit-chimera 的实现对照。
- [system/framework/DINIT.md](system/framework/DINIT.md)：framework 的 dinit 实现。
- [system/framework/VERIFY.md](system/framework/VERIFY.md)：框架验证流程。
- [system/framework/COMPARISON.md](system/framework/COMPARISON.md)：与 Artix、Chimera、KaOS 的服务对照。
