# 状态

最后更新：2026-12-23。详细状态见 [docs/STATUS.md](docs/STATUS.md)。

- 仓库只保留 dinit；Legion、Mech、TB321FU 三台主机当前均可求值。
- 主机目录已统一为 `apps/`、`desktop/`、`system/`、`hardware/`；共享配置在 `config/{apps,desktop,system}/`，模块定义在 `modules/`。
- swayimg 和 flatpak 已改为共享配置；swayimg 的包补丁位于 `pkgs/`。
- TB321FU 使用 Noctalia 插件键盘，wvkbd 配置已移除；Nvim 不再保留主机专属过渡配置。
- 文档已扁平化为 `docs/*.md`。
- 仓库重构尚未提交 git；新结构尚未部署到所有实际设备。
- 待处理：把仍存在于 `config/`、`hosts/` 的包 override 迁移到 `pkgs/`，以及 TB321FU Droidloom/ADB、agenix 和部署验证。
