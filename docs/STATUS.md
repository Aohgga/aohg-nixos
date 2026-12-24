# 状态

最后更新：2026-12-24。

## 当前状态

- 仓库只保留 dinit 实现；systemd 入口和回退配置已删除。
- Legion、Mech、TB321FU 三台主机的 NixOS 配置都能求值。
- 主机入口统一为 `hosts/<Host>/default.nix`，主机侧的 `profiles/` 已移除；system profile 构建器仍在 `system/profiles/system.nix`。
- 主机目录按 `apps/`、`desktop/`、`system/`、`hardware/` 分类。共享配置在 `config/{apps,desktop,system}/`，模块定义在 `modules/`，TB321FU 专属模块在 `modules/tb321fu/`。
- 通用应用和桌面配置已从主机目录迁入共享配置；主机侧只保留主机差异。swayimg、flatpak 是三台主机共用配置；swayimg 的点阵字体补丁是 `pkgs.swayimg-legion`，只有 Legion 选择该包；字体配置保留在主机。
- TB321FU 的键盘使用 Noctalia 插件，`wvkbd` 相关配置已删除；Nvim 不再保留主机专属过渡配置。
- Mech 当前已在新 dinit 结构上运行；Legion 与 TB321FU 的部署和真机验证仍需在各自设备完成。
- 旧 systemd 配置的最后一个 NixOS system profile 世代是 576；从 577 代起是 dinit 配置。
- `nrs` 的启动项 generation 已改为继承 NixOS system profile 世代号；早期独立编号的条目按安装顺序保留，随后退出保留窗口。该功能需要重建系统后生效。
- 最近合入的修复包括 Noctalia 的 XDG 数据目录、greetd 启动计时标记、`boottime` 负数时间和用户 dinit 日志目录；部分仍需下次启动后复核。
- 包版本和密文已有更新，包括 TB321FU 的 Denial/Droidloom、Zen Browser 以及 agenix 接收者重新加密。
- 文档已改为 `docs/*.md` 单层结构，框架说明保留在 `system/framework/*.md`。

## 已验证

```sh
cd system
nix-instantiate default.nix -A nixosConfigurations.Legion.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.Mech.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.tb321fu.config.system.build.toplevel
```

以上三台主机当前均求值通过。Mech 已在 dinit 新结构上运行。

TB321FU 是 aarch64 主机；x86_64 上求值可以，但构建 `bootFiles` 需要 aarch64 builder 或 qemu-user。

## 待处理

- 将 `config/`、`hosts/` 中仍残留的包 override/生成包迁移到 `pkgs/`：
  - `config/apps/Terminal/yazi.nix`
  - `config/apps/Video/mpv.nix`
  - `config/apps/Video/gpu-screen-recorder.nix`
  - `config/apps/Utility/wl-kbptr.nix`
  - `config/apps/Game/prismlauncher.nix`
  - `config/apps/Audio/musicfox.nix`
  - `config/apps/Utility/dsh-tui.nix`
  - `config/desktop/input/default.nix`
  - `hosts/Legion/hardware/boot-hardware.nix`
  - `hosts/Mech/hardware/boot-hardware.nix`
- TB321FU 的 Droidloom cgroup 与自动 ADB 修复已构建，仍需重启后验证。
- 新的 `nrs` 世代号继承需要在安装新系统后完成一次 `nrs switch` 或 `nrs boot` 过渡；旧编号条目仍会在保留窗口内显示。
- QEMU 集成测试最近未运行；TB321FU 的 aarch64 启动产物仍需实际架构环境验证。
- 仓库中仍有历史持久化残留和过期 generation 需要按 `nrs verify`/`nrs gc` 的检查结果清理。
- Legion 与 TB321FU 仍需部署并验证当前新结构。

## 已知限制

- `nrs switch` 是非原子热切换；完整更新用 `nrs boot` + 重启，见 [atomic-updates.md](./atomic-updates.md)。
- 没有 bootloader 级 boot counting；健康门槛回退只覆盖进入用户态后的失败。
- 用户会话没有独立 cgroup 委托；资源限制作用于系统服务。
- dinit-chimera 对照中的 LUKS/LVM/ZFS initrd 支持仍未实现。
