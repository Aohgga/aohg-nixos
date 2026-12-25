# systemd → dinit 迁移

本仓库从 systemd 配置迁移到 dinit，现在只保留 dinit 实现；systemd 入口和回退配置已经删除。

## 结果

- Legion、Mech、TB321FU 都使用 dinit 作为 PID 1。
- 构建和维护入口是 `system/` 与 `nrs`；不再使用 nixos-rebuild。
- 目录按 `config/`（共享声明）、`modules/`（模块定义）、`hosts/`（主机声明）、`pkgs/`（包定义）分层。
- 之前的 systemd 配置保留在 git 历史中，不再作为运行路径。

## 世代编号

- 旧 systemd 配置最后使用的 NixOS `system` profile 世代是 **576**。
- 从 **577** 代起是 dinit 配置。早期 `nrs` 使用独立计数器（history 第 1 代对应 NixOS 577 代）。
- 现在的新启动项 generation 使用 NixOS system profile 世代号；旧的独立编号条目按安装顺序保留，并逐步退出保留窗口。

## init 与运行时

| systemd | 现在 |
| --- | --- |
| systemd PID 1 | dinit PID 1（`system/framework`） |
| journald | syslogd + 日志文件 |
| logind | elogind |
| resolved | resolvconf + NetworkManager |
| timesyncd | chrony |
| systemd-udev | eudev |
| tmpfiles | systemd-tmpfiles（作为 stage 2 任务/服务） |
| systemd 用户会话 | turnstile + PAM |
| 用户服务 | dinit 用户实例 |

启动、设备、服务和会话由 framework 的 NixOS 模块生成 dinit 服务文件。网络、蓝牙、电源、会话等服务的启用和主机差异写在声明配置中；服务实现和选项在 `modules/` 或 `system/framework/`。

## 构建与安装

- 构建入口：`system/default.nix`；主机入口在 `hosts/<Host>/default.nix`。
- 输出：`nixosConfigurations.{Legion,Mech,tb321fu}` 和对应 `packages`。
- `nrs` 取代 nixos-rebuild：支持 `switch`、`build`、`boot`、`plan`、`rollback`、`list`、`diff`、`check`、`verify`、`update`、`bump`、`gc`、`doctor` 等；`nrs-dinit` 已移除。
- `nrs switch` 是非原子热切换；内核、initrd、PID 1 和完整用户态切换使用 `nrs boot` + 重启。
- 构建 TB321FU 的 `bootFiles` 需要 aarch64 环境。

## 引导

- 启动项由 nrs 生成，使用 systemd-boot 菜单；新启动项的 generation 与 NixOS system profile 世代号一致。
- 每次安装保留独立 generation；loader 默认项只在健康检查通过后提交。
- Plymouth、关机 splash 和 VT guard 在 framework 中实现；关机 hook 负责 splash、VT 和卸载的收尾。

## 持久化

- 保留 `aohg.persistence.{system,home}.{directories,files}` 接口。
- 持久化目录使用 bind mount，单文件可选 bind mount 或 symlink；父目录与其子路径不能同时声明。Mech/TB321FU 的 btrfs wipe 在 initrd 挂载 root 前执行。
- 主机持久化根和策略在 `hosts/<Host>/system/persistence.nix`；持久化目录/文件在 `config/` 或 `hosts/` 中声明，模块只提供实现。
- `/nix` 和其下的 store 在关机阶段通常只能 remount 只读；完整卸载仍受运行中的 plymouth/dinit helper 限制。

## 图形、输入与硬件

- NVIDIA modeset、Intel VA-API、Vulkan 和图形会话环境变量在图形会话启动链中配置。
- 图形会话变量走 PAM 环境，不再依赖 systemd sessionVariables。
- 主机硬件配置放在 `hosts/<Host>/hardware/`；TB321FU 的硬件模块在 `modules/tb321fu/hardware/`。
- VirtualBox、lact、reims-vgpu、uinput 等由对应模块提供，启用和主机差异在声明层。
- Noctalia 主题、Umbriel 显示、键盘插件和输入法配置在 `config/desktop/` 或主机声明中；键盘插件是 Noctalia 插件路径，不使用 wvkbd。

## 包与目录结构

旧结构把应用包和用户配置分在不同树中；当前结构：

- `config/apps/`：共享应用声明；应用自己的 home 配置和包安装可以放在同一个文件。
- `config/desktop/`：共享桌面声明；主题、输入、显示。
- `config/system/`：共享系统声明。
- `hosts/<Host>/`：主机声明；`apps/`、`desktop/`、`system/`、`hardware/` 只保留主机差异。
- `modules/`：模块定义；TB321FU 专属模块在 `modules/tb321fu/`。
- `pkgs/`：本地 packages 和补丁。
- `resources/`：共享主题、补丁和静态资源。

通用内容优先进入 `config/` 或 `modules/`，避免各主机重复；包定义和 override 不放入声明目录。

## 验证与已知差异

- 三台主机的配置要求值通过；框架相关的 QEMU/真机验证另行执行。
- 已缺失或未移植的 systemd 能力包括 `systemd-coredump`、`nvidia-persistenced`、完整用户 cgroup 委托和 bootloader 级 boot counting。
- 没有 boot counting；自动回退只覆盖进入用户态后的健康检查失败。
- LUKS/LVM/ZFS 的 initrd 支持未实现；复杂根需要额外 stage-1 脚本。
- 详细更新与回滚语义见 [atomic-updates.md](./atomic-updates.md)，升级流程见 [upgrades.md](./upgrades.md)。
