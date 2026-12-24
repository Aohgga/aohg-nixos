# 服务模块说明

这里是 framework 内置服务模块的说明。当前仓库的实际实现和启用状态以
`system/framework/modules/dinit/services-*.nix`、`modules/services/` 以及
`hosts/`、`config/` 的声明为准。

- 系统默认启用 elogind（`services.logind.enable = true`）；seatd 作为可选服务保留。
- 桌面使用 Wayland（Umbriel/Noctalia），Xorg 仅作为兼容路径保留，不是默认配置。
- 新增服务时按 [docs/AGENTS.md](../../../../docs/AGENTS.md) 的分层规则实现，不要把
  systemd 服务文件直接复制进来。
