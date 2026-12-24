# AGENTS.md

本文件是仓库根目录的入口规则。详细规则见 [docs/AGENTS.md](docs/AGENTS.md)；目录与运行机制说明见 [docs/README.md](docs/README.md)。

## 结构

- 共享声明配置在 `config/`，按 `apps/`、`desktop/`、`system/` 分类。
- 主机声明配置在 `hosts/<Host>/`，按 `apps/`、`desktop/`、`system/`、`hardware/` 分类；TB321FU 的入口是 `hosts/tb321fu/default.nix`。
- 模块定义在 `modules/`；TB321FU 专属模块在 `modules/tb321fu/`。
- 包定义、补丁和 override 在 `pkgs/`。
- 构建入口、system profile 构建器、framework 在 `system/`；维护脚本在 `scripts/`。
- 主要文档统一放在 `docs/` 单层目录；框架实现说明在 `system/framework/*.md`。

## 规则

- `modules/` 只放模块定义（options、服务实现、dinit 封装等）；`hosts/` 和 `config/` 只放声明式配置，不能定义模块。
- `hardware/` 和字体配置是主机专属部分；主题及其他能通用的配置优先放到 `config/` 或 `modules/`。
- 包定义和 package override 不要放进 `hosts/` 或 `config/`；本地包通过 `pkgs/updatable.txt`、`nrs update` 和 `nrs bump` 维护。
- 当前只有 dinit 实现，不要添加 systemd 入口或回退配置。
- 不要擅自修改格式、缩进、键顺序或 import 顺序；整理前先得到明确同意。
- 修改 shared/host 配置后，确认 Legion、Mech、TB321FU 三台主机都能求值；TB321FU 的 `bootFiles` 在 x86_64 上需要 aarch64 builder 或 qemu-user。
- 只有用户明确要求时才提交或推送；一次提交只做一件事。

## 验证

```sh
cd system
nix-instantiate default.nix -A nixosConfigurations.Legion.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.Mech.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.tb321fu.config.system.build.toplevel
```

纯文档改动不需要构建。框架改动和运行态验证按 [docs/AGENTS.md](docs/AGENTS.md) 执行。
