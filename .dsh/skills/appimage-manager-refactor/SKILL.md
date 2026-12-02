---
name: appimage-manager-refactor
description: Use when working on the AppImage Manager (C++23 + meson + noctalia-ui, in aohg-nixos/pkgs/appimage-manager): changing its UI to match luciole/noctalia, fixing tooltips, dropdowns, fonts, colors, install page, or window decoration, or building and verifying it locally. Points to the project AGENTS.md and the refactor playbook with root causes of past failures.
---

# AppImage Manager 重构经验

项目路径：`/home/aohg/.config/aohg-nixos/pkgs/appimage-manager`

先读这两份文件，它们包含完整规范和历史根因：

- `AGENTS.md`：构建/验证命令、代码地图、硬性规则（10 条踩坑规范）
- `docs/playbook.md`：每个症状的根因与修复（tooltip、Select 路由、DeferredCall、配色模板、字体、布局、装饰）

## 最容易再犯的几件事

1. **UI 先照 luciole/noctalia 的现成实现**，不要自创控件：
   - luciole：`/home/aohg/Documents/deepseek-harness/default-workspace/refs/luciole`
   - noctalia（含 `lib/`）：`/home/aohg/Documents/deepseek-harness/default-workspace/refs/noctalia`
2. 弹层点击不生效：条目激活走 `DeferredCall::callLater`，主循环必须挂 `DeferredCallPollSource`
   （模板 `pkgs/appimage-manager/skills/deferred-call-poll-source.h`），并把弹层事件无条件交给 `onPointerEvent`。
3. tooltip 不显示：需要每 100ms `requestLayout() + requestRedraw()`（只 requestRedraw 不行），
   用 `Node::hitTest` 找 area，Button 走 `button->inputArea()`。表格模板见 `pkgs/appimage-manager/skills/tooltip-table.md`。
4. 配色：模板 `home/desktop/theme/appimage-manager/colors.toml`（aohg-nixos 仓库内） 必须有三节
   `[colors]`/`[dark]`/`[light]`；切换后重建场景。
5. 字体：`surface->renderTarget().setTextScale()` + 重建；字体家族用 fontconfig 枚举。
6. designated initializer 顺序必须与结构体字段声明一致。

## 本地验证

```bash
scripts/build.sh                    # 构建，输出 store 路径，顺带统计 warning
scripts/verify-ui.sh manager        # 隔离环境启动 + 截图
scripts/verify-ui.sh settings
scripts/verify-ui.sh install /path/to/App.APPIMAGE
```

桌面启动的实例带 `PrivateTmp`，日志要从 `/proc/<pid>/root/tmp/` 读，方法见
`pkgs/appimage-manager/skills/systemd-private-tmp-logs.md`。本机 umbriel 不接受 wlr-virtual-pointer 注入，
点击/悬停类交互无法自动验证：改完说明需要用户部署后确认的具体操作。

## 交付要求

- 中文回复；给出构建 hash、截图或日志作为证据。
- 部署由用户执行：`cd ~/.config/aohg-nixos && sudo nixos-rebuild switch --file default.nix --attr nixosConfigurations.Mech`
- 调试钩子（`AIM_TEST_HOVER`、`fprintf` 探针）验证完必须删除并重新构建。
