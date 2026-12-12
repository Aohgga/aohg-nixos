# mpv UI：基于 noctalia UI 的播放器控制条

给新会话/新开发者的设计文档。目标：解决 mpv 的 UI 问题（点阵字体、美化），
同时不牺牲原版 mpv 的硬解与渲染质量。

## 结论

不接管视频渲染。用 **mpv 引擎 + JSON IPC + noctalia UI layer-shell overlay**：

```
mpv-ui 包装命令
├── mpv（原版）--no-osc --input-ipc-server=$XDG_RUNTIME_DIR/mpv-ui.sock
└── mpv-ui（noctalia UI）连接 socket，渲染控制条 overlay
```

视频 100% 由原版 mpv 渲染，UI 是独立进程；点阵字体和美化都在 UI 层解决。

## 背景：为什么 celluloid 硬解不如原版

- celluloid 把 libmpv 嵌入 GTK 的 GL 区域，渲染走 libmpv render API（OpenGL），
  不是 mpv 原生的 `vo=gpu-next` + Vulkan/dmabuf-wayland 路径。
- 硬解和画质依赖 `hwdec`、`vo`、`gpu-api`、`gpu-context`、dmabuf 导入、色彩管理
  一整串配置，libmpv 前端很难配到和原生 mpv 一致。
- 所以：UI 自己画 ≠ 视频自己画。保持 mpv 原生视频窗口，是保留硬解体验的
  唯一低成本路径。

## 架构

两个进程：

- **mpv（原版）**：`--no-osc --no-osd-bar --input-ipc-server=$XDG_RUNTIME_DIR/mpv-ui.sock "$@"`。
  保留 libass 字幕、mpv 快捷键、全部渲染能力。
- **mpv-ui（noctalia UI）**：连接 socket，订阅属性，渲染 layer-shell overlay
  （`zwlr_layer_shell_v1`，layer = overlay/top，anchor = bottom|left|right）。
  鼠标移动、暂停、启动时显示，2–3 秒后隐藏。读取 noctalia 渲染的配色文件。

## IPC 细节（mpv JSON IPC）

Unix socket，`\n` 结尾 JSON。

订阅属性（`observe_property`，每个属性单独 id）：

```
time-pos, duration, pause, volume, mute, fullscreen,
idle-active, eof-reached, media-title, playlist-pos, playlist-count,
video-params
```

事件示例：

```json
{"event":"property-change","id":1,"name":"time-pos","data":12.34}
{"event":"file-loaded"}
{"event":"end-file"}
{"event":"shutdown"}
```

命令示例：

```json
{"command":["set_property","pause",true]}
{"command":["seek",30,"absolute+exact"]}
{"command":["set_property","volume",80]}
{"command":["playlist-next"]}
{"command":["set_property","fullscreen",true]}
{"command":["quit"]}
```

实现要点：

- 进度条拖动时 `seek` 节流（约 60ms 一次），松开时发一次 `absolute+exact`。
- 本地缓存 volume/pause/time，以事件为准，命令后不做乐观更新。
- 属性 id 与 name 对应表集中管理。

## overlay 与输入

- layer-shell：`layer = overlay`、`keyboard_interactivity = none`（键盘给 mpv）、
  `anchor = bottom|left|right`，高度按控制条。
- **input region** 只覆盖控制条实际区域；透明区域不接收鼠标，否则视频右键菜单
  和双击失效。
- 全屏：MVP 只保证“mpv 全屏时 overlay 贴底”；窗口化定位需要窗口几何，先不做。
- 多显示器：overlay 应放在视频所在输出。两条路：
  1. `wlr-foreign-toplevel-management`（需确认 umbriel 是否支持）；
  2. 简化：仅主输出显示（MVP）。
- 字幕遮挡：控制条显示时临时 `set_property sub-pos` 上移，隐藏时恢复；
  或先接受半透明遮挡（MVP）。

## 点阵字体

- 用 noctalia UI 的字体接口（参考已有 appimage-manager 的用法）。
- fontconfig 匹配 `WenQuanYi WenQuanYi Bitmap Song` / `Terminess Nerd Font`，
  按像素尺寸渲染；关闭 antialias，直接用 bitmap strike 尺寸（9/10/11/12pt →
  12/13/15/16px）。
- 若 UI 文本接口只支持缩放轮廓字体，用底层 FreeType `FT_LOAD_MONOCHROME` /
  `FT_RENDER_MODE_MONO` 路径，或自己写一个逐字贴图的 bitmap 文本渲染器。
- 先做 M0 demo 验证清晰度。

## 主题配色

在 `nixos/desktop/theme/theme.nix` 的 noctalia 配置里加模板：

```toml
[theme.templates.user.mpv_ui]
input_path  = "$XDG_CACHE_HOME/noctalia/mpv-ui/colors-input"
output_path = "$XDG_CACHE_HOME/noctalia/mpv-ui/colors"
```

用 noctalia 配色变量（`colors.surface_container`、`primary` 等）渲染；
UI 用 inotify 监听文件变化，主题切换后重绘。

## Nix 集成

- 包：`mpv-ui`（C++ + noctalia UI + meson/CMake），可放独立仓库（像
  appimage-manager）或 `pkgs/mpv-ui/`。
- 依赖：noctalia UI、wayland / wayland-protocols / wlr-protocols、
  json 库、fontconfig、freetype。
- 包装命令：`mpv-ui`（启动 mpv + UI，处理 socket 生命周期）。
- 配置：`nixos/apps/AudioVideo/mpv.nix` 保留现有 mpv 配置（modernz 可留给字幕
  OSD 或去掉），`nixos/apps/AudioVideo/mpv.nix` 加 UI 包。

## MVP 与里程碑

- **M0（1–2 天）**：layer-shell 窗口 + 点阵字体一行文本 + 半透明背景 +
  正确 input region。验证 umbriel 上可显示、可点击、字体清晰。
- **M1（约一周）**：IPC + 控制条。播放/暂停、进度条（点击跳转）、时间、音量、
  全屏、wrapper 生命周期。
- **M2**：自动隐藏/鼠标唤醒、字幕避让、播放列表、字幕/音轨菜单、主题监听。
- **M3**：多显示器、窗口化定位、HDR 指示、截图按钮。

## 风险与坑

- 不要碰视频渲染：引入 libmpv 渲染就回到 celluloid 的老路。
- layer-shell 透明区域必须不接收输入。
- `keyboard_interactivity = none`，否则 mpv 收不到快捷键。
- socket 在 `$XDG_RUNTIME_DIR`，mpv 与 UI 同一用户。
- HiDPI：overlay 坐标用逻辑像素，注意 scale。
- mpv 退出/崩溃时 UI 必须退出；UI 崩溃不能影响 mpv。
- 全屏切换时 layer-shell 的 anchor/尺寸可能需重绘（监听 fullscreen 属性）。
- modernz 与新 OSD 二选一，避免打架。

## 验证清单

- `mpv --hwdec=auto-safe --vo=gpu-next` 播放 4K HEVC/AV1/HDR，确认硬解与画质
  和原版一致（`mpv --msg-level=vd=v` 看 hwdec 状态）。
- 全屏/窗口切换、多显示器、点阵字体 12px 清晰度。
- 快捷键、字幕、音轨、播放列表。
- 主题切换后 UI 配色跟随。
- UI 崩溃、mpv 崩溃、socket 断开的表现。

## 新会话起步提示

> 目标：为 mpv 做一个基于 noctalia UI 的 layer-shell 控制条（不接管视频渲染）。
> 先实现 M0 原型：layer-shell 窗口 + 点阵字体（WenQuanYi Bitmap Song /
> Terminess，按 pixel size 渲染、禁用 antialias）+ input region。然后 M1 接
> mpv JSON IPC（socket 路径 `$XDG_RUNTIME_DIR/mpv-ui.sock`），实现播放/暂停、
> 进度条、时间、音量、全屏。参考已有 appimage-manager 项目的 noctalia UI 用法
> 和 Nix 打包方式。
