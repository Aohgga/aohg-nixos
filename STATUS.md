# 状态

最后更新：2026-12-24。详细状态见 [docs/STATUS.md](docs/STATUS.md)。

- 仓库只保留 dinit；Legion、Mech、TB321FU 三台主机当前均可求值。
- 主机入口已统一为 `hosts/<Host>/default.nix`；主机侧的 `profiles/` 已移除。
- 共享配置在 `config/{apps,desktop,system}/`，模块定义在 `modules/`；通用应用和桌面配置已迁入共享配置。
- Mech 当前已切换到 dinit 新结构；Legion 与 TB321FU 的部署验证仍需在各自设备完成。
- 旧 systemd 配置的最后一个 NixOS 世代是 576；dinit 从 577 代开始。新的 `nrs` 启动项 generation 继承 NixOS system profile 世代号，旧编号条目按安装顺序保留并逐步退出。
- 最近合入的修复包括 Noctalia 的 XDG 数据目录、greetd 启动计时标记、`boottime` 的负数时间问题以及用户 dinit 日志目录。
- 待处理：把 `config/`、`hosts/` 残留的包 override/生成包迁移到 `pkgs/`，TB321FU Droidloom/ADB 与 aarch64 启动验证，QEMU 集成测试，以及旧持久化残留和过期 generation 清理。
