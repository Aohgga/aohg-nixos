# 状态

最后更新：2026-12-23。

## 当前状态

- 仓库只保留 dinit 实现；systemd 入口和回退配置已删除。
- Legion、Mech、TB321FU 三台主机的 NixOS 配置都能求值。
- 主机目录统一的分类为 `apps/`、`desktop/`、`system/`、`hardware/`、`profiles/`。
- 共享配置在 `config/{apps,desktop,system}/`；模块定义在 `modules/`；TB321FU 专属模块在 `modules/tb321fu/`。
- 通用应用和桌面配置已从主机目录迁入共享配置；主机侧只保留主机差异。
- swayimg、flatpak 现在是三台主机共用配置；swayimg 的点阵字体补丁在 `pkgs/default.nix`。
- TB321FU 的键盘使用 Noctalia 插件，`wvkbd` 相关配置已删除；Nvim 不再保留主机专属过渡配置。
- 文档已改为 `docs/*.md` 单层结构，旧的 `docs/dinit/` 已删除。
- 仓库重构尚未提交 git，也未部署到所有实际设备。

## 已验证

```sh
cd system
nix-instantiate default.nix -A nixosConfigurations.Legion.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.Mech.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.tb321fu.config.system.build.toplevel
```

以上三台主机当前均求值通过。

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
  - `hosts/Legion/hardware/boot-hardware.nix`
  - `hosts/Mech/hardware/boot-hardware.nix`
  - `hosts/tb321fu/default.nix` 的 `defaultCursor`
- TB321FU 的 Droidloom cgroup 与自动 ADB 修复已构建，仍需重启后验证。
- 平板 agenix secret 仍需 admin age 私钥重新加密；当前登录密码由 `password.nix` 提供。
- 新的主机结构和共享配置尚未提交、尚未部署；部署前需要确认 Mech、Legion 和 TB321FU 的切换顺序。
- QEMU 集成测试未在本轮运行；TB321FU 的 aarch64 启动产物仍需实际架构环境验证。
- 仓库中仍有历史持久化残留和过期 generation 需要按 `nrs verify`/`nrs gc` 的检查结果清理。

## 已知限制

- `nrs switch` 是非原子热切换；完整更新用 `nrs boot` + 重启，见 [atomic-updates.md](./atomic-updates.md)。
- 没有 bootloader 级 boot counting；健康门槛回退只覆盖进入用户态后的失败。
- 用户会话没有独立 cgroup 委托；资源限制作用于系统服务。
- dinit-chimera 对照中的 LUKS/LVM/ZFS initrd 支持仍未实现。
