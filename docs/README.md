# aohg-nixos 架构与操作

Legion、Mech、TB321FU 的 NixOS 配置，使用 dinit 作为 PID 1，不使用 systemd。仓库当前只保留 dinit 实现。

## 文档

- [AGENTS.md](./AGENTS.md)：修改规则、目录边界、模块与声明配置的约定。
- [STATUS.md](./STATUS.md)：当前状态、已验证范围和待处理项。
- [atomic-updates.md](./atomic-updates.md)：`nrs switch` 与 `nrs boot` 的更新边界。
- [upgrades.md](./upgrades.md)：依赖、本地包和框架升级流程。
- [migration-systemd-to-dinit.md](./migration-systemd-to-dinit.md)：从 systemd 迁移到 dinit 的历史和当前差异。
- [tb321fu-keypad.md](./tb321fu-keypad.md)：TB321FU 独立屏幕键盘的触发、CSS、预留、模糊、图标和验证方式。
- [chimera-comparison.md](./chimera-comparison.md)：与 dinit-chimera 的实现对照。
- [DINIT.md](../system/framework/DINIT.md)：framework 的 dinit 实现与系统服务。
- [VERIFY.md](../system/framework/VERIFY.md)：框架和真机验证流程。
- [COMPARISON.md](../system/framework/COMPARISON.md)：与 Artix、Chimera、KaOS 的服务对照。

## 目录职责

| 路径 | 职责 |
| --- | --- |
| `system/` | 构建入口、system profile 构建器、dinit framework 和系统级实现 |
| `hosts/<Host>/` | 主机声明配置、`apps/`、`desktop/`、`system/`、`hardware/` |
| `config/` | 三台主机共享的声明配置，固定为 `apps/`、`desktop/`、`system/` |
| `modules/` | 模块定义：options、服务实现、dinit 服务封装等；TB321FU 专属模块在 `modules/tb321fu/` |
| `pkgs/` | 本地包定义、包补丁和 overlay；版本更新入口在 `pkgs/updatable.txt` |
| `resources/` | 共享主题、补丁等静态数据 |
| `secrets/` | agenix 密文；`agenix-rules.nix` 定义规则 |
| `scripts/` | `nrs`、`check.sh`、`verify.sh`、`update-pkgs.nix`、`systemd-eval.nix` |
| `npins/` | nixpkgs、flake 输入等版本 pin |

### 主机、共享配置与模块

- `hosts/<Host>/` 和 `config/` 只放**声明式配置**：设置选项、版本、路径、包安装和 import。
- `modules/` 放**模块定义**：`options`、`mkOption`、`mkEnableOption`、服务/任务实现和 dinit 封装。
- 主机专属模块实现仍放在 `modules/`，例如 TB321FU 的 `modules/tb321fu/`；hosts 里不能放模块定义。
- 主机目录按 `apps/`、`desktop/`、`system/`、`hardware/` 分类。`hardware/` 和字体配置是主机专属部分；主题及其他能通用的部分放在 `config/` 或 `modules/`。
- 根 `config/` 按 `apps/`、`desktop/`、`system/` 分类，没有 `hardware/`。
- `hosts/<Host>/apps/`、`desktop/`、`system/` 只保留无法共享的主机差异；目录可以为空。
- TB321FU 硬件模块在 `modules/tb321fu/hardware/`；该主机的声明配置在 `hosts/tb321fu/`。

当前三台主机共享 `config/apps/Graphics/swayimg.nix`、`config/apps/System/flatpak.nix` 等通用应用配置；swayimg 的点阵字体补丁是 `pkgs.swayimg-legion`，由 Legion 通过声明选择，Mech/TB321FU 使用通用 `pkgs.swayimg`。

## 构建

```sh
cd system

nix-instantiate default.nix -A nixosConfigurations.Legion.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.Mech.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.tb321fu.config.system.build.toplevel
```

输出：

- `nixosConfigurations.{Legion,Mech,tb321fu}`
- `packages.x86_64-linux.{legion,mech}`
- `packages.aarch64-linux.tb321fu`

TB321FU 是 aarch64 主机。在 x86_64 上可以求值；构建它的 `bootFiles` 需要 aarch64 builder 或 qemu-user。

主机入口是 `hosts/<Host>/default.nix`；`nrs` 默认按当前主机选择。TB321FU 的构建需要对应架构环境。

## nrs

`nrs` 是系统安装后的唯一维护命令，源码在 `scripts/nrs.sh.in`，通过 `modules/system/nrs.nix` 安装。

新安装的启动项和 `/boot/dinit/gen-N` 使用 NixOS system profile 的世代号；历史上用独立编号的 `nrs` 世代会按安装顺序保留，直到退出 `NRS_KEEP` 窗口。

| 命令 | 作用 |
| --- | --- |
| `nrs` / `nrs switch` | 构建并立即 activate，重载活跃用户 dinit 服务并重启 Noctalia，重启变化的系统服务；非原子热切换 |
| `nrs plan` | 构建并预览将启停或重启的服务 |
| `nrs build` | 只构建 boot files |
| `nrs boot` | 安装为新的启动项；重启后原子生效 |
| `nrs list` | 列出 generation、启动项类型和 loader 默认项 |
| `nrs rollback [gen]` | 将 loader 切回上一代或指定 generation |
| `nrs generations` | 列出历史 generation |
| `nrs diff` | 比较当前系统和构建结果 |
| `nrs check` | 只求值配置 |
| `nrs verify` | 在当前系统上执行装机后自检 |
| `nrs update` | 更新 `npins` pin 和 `pkgs/updatable.txt` 中的本地包 |
| `nrs bump [pkg…]` | 只更新指定的本地包 |
| `nrs gc` | 清理旧 generation、`/boot` 和兼容的旧 store 路径 |
| `nrs doctor` | 检查 `/boot`、挂载、secrets、代理和 PID 1 |
| `nrs version` | 显示版本、主机和 profile |

`nrs switch` 会在 activation 后重新执行 `home-activate-*` 任务（其中会重载活跃用户的 dinit 服务并重启 Noctalia），再处理系统服务变更；它仍不是原子更新：它不会替换 PID 1、内核或 initrd，也不会热重启 dbus、elogind、polkit、greetd、NetworkManager 等核心服务。需要完整系统切换时使用 `nrs boot`，然后重启。健康检查、loader 默认项提交和回退边界见 [atomic-updates.md](./atomic-updates.md)。

常用环境变量：

- `PROFILE=...` 覆盖默认的 `hosts/<Host>/default.nix`。
- `NRS_KEEP=5` 控制 `/boot` 保留代数。
- `NRS_HOST` 覆盖主机名检测。
- `NRS_SKIP_HEALTH=1` 跳过 switch 后的健康门槛。
- `NRS_NOM=0` 关闭构建日志的 nom 渲染。

## 运行机制

### dinit 与 framework

`system/framework/` 是 dinit 系统的实现：initrd、PID 1、dinit 服务/任务、早期启动、设备等待、用户会话和关机流程都在这里。它把 dinit-service(5) 的原生键映射为 NixOS 模块，不使用 systemd service 定义。

- boot/early 服务、targets 和用户服务由 framework 生成。
- dinit 用户会话由 turnstile 管理，PAM 负责会话联动。
- 日志使用 syslogd；系统服务日志在 `/var/log/dinit`，用户 dinit 服务日志在 `~/.local/state/dinit`。网络/解析、时间、设备等服务由仓库内对应模块提供。
- `boottime` 读取 `/run/boot` 中的启动标记和服务计时；greetd 启动时会写入标记。
- 每个带 `command` 的系统服务默认有 `/system/<name>` cgroup；限制通过 `dinit.cgroups` 声明。
- user session 没有 cgroup 委托，资源限制作用于系统服务。

### 持久化与 home

持久化目录和文件通过 `aohg.persistence.{home,system}` 在 `config/` 或 `hosts/` 中声明；目录使用 bind mount，单文件可选 bind mount 或 symlink（通过 `method` 指定）。同一目录与其子路径不能同时声明，求值时会由断言拒绝。实现配合 btrfs wipe，模块只提供实现和选项。主机自己的持久化根、系统路径及持久化策略在 `hosts/<Host>/system/persistence.nix` 声明。

用户 home 文件由 `aohg.home` 部署。应用自己的 home 配置登记在应用模块中；主机只在必要处声明主机级路径。

### 启动、关机与验证

- `nrs` 生成 systemd-boot 启动项；新启动项 generation 使用 NixOS system profile 的世代号，loader 默认项由 nrs 维护。
- 关机路径包含 plymouth 与 VT guard，避免关机时 fbcon 文本覆盖 splash；具体实现和调试入口见 system/framework。
- 装机后运行 `nrs verify` 或 `scripts/verify.sh`；快速运行态检查用 `scripts/check.sh`。

## 文档维护

`docs/` 保持单层：文档直接放在 `docs/*.md`，不再使用 `docs/dinit/` 或更深层目录。框架实现说明放在 `system/framework/*.md`。新增文档时在同层创建文件，并在本文件和相关文档中加链接。
