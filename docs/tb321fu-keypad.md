# TB321FU 屏幕键盘

`tb321fu-keypad` 是 TB321FU 专属的独立屏幕键盘。它直接使用 Wayland layer-shell、`wl_shm`、Cairo/Pango 和 `/dev/uinput`，不依赖 GTK、ydotool 或 Noctalia 插件。

## 组件位置

| 内容 | 位置 |
| --- | --- |
| 独立键盘源码 | `pkgs/tb321fu/keypad/` |
| CSS 示例 | `pkgs/tb321fu/keypad/style.css.example` |
| Noctalia 图标字体 | 由包安装到 `$out/share/tb321fu-keypad/noctalia-tabler.ttf` |
| 系统安装和持久化 | `hosts/tb321fu/desktop/default.nix` |
| 热角触发 | `hosts/tb321fu/desktop/umbriel/general.nix` |
| 快捷键触发 | `hosts/tb321fu/desktop/umbriel/keybinds.nix` |
| 模糊规则 | `hosts/tb321fu/desktop/umbriel/layer-rules.nix` |
| layer 动画 | `hosts/tb321fu/desktop/umbriel/general.nix` |
| 锁屏回退插件 | `modules/tb321fu/desktop/tb321fu-noctalia-keypad.nix` |

## 打开和关闭

当前有三种打开方式：

1. UMBRIEL 右下角热角，延迟 400ms：

   ```nix
   hot_corners.bottom_right = {
     action = "spawn tb321fu-keypad";
     delay_ms = 400;
     enabled = true;
   };
   ```

2. `Mod+Shift+Escape`：

   ```nix
   "Mod+Shift+Escape" = {
     action = "spawn tb321fu-keypad";
     repeat = false;
   };
   ```

3. Noctalia 栏上的键盘按钮。这个按钮的 action 由 Noctalia 运行时设置管理，不在本仓库的 Nix 配置中；命令指向 `tb321fu-keypad` 即可。

键盘进程只运行一个实例。再次执行 `tb321fu-keypad` 会切换显示/隐藏；按键盘上的 `隐藏` 键也只会取消映射，进程继续驻留，下次打开不需要重新启动。

## CSS 自定义

CSS 配置路径：

```text
~/.config/tb321fu-keypad/style.css
```

该目录通过 `aohg.persistence.home.directories` 持久化。可以复制安装后的示例文件开始：

```sh
mkdir -p ~/.config/tb321fu-keypad
cp /run/current-system/sw/share/tb321fu-keypad/style.css.example \
  ~/.config/tb321fu-keypad/style.css
```

编辑文件后运行中的键盘会自动重新加载，不需要重启。颜色和字体仍会在 Noctalia 主题或设置变化时重新读取。

这里的 CSS 是键盘自绘使用的自定义属性文件，不是 GTK Widget CSS。支持 `:root { ... }` 中的属性声明和 `/* ... */` 注释。颜色支持：

- `#rgb`
- `#rgba`
- `#rrggbb`
- `#rrggbbaa`
- `rgb()`
- `rgba()`
- 内置角色名：`background`、`key-background`、`key-text`、`key-function-background`、`key-function-text`、`key-selected-background`、`key-selected-text`、`primary`、`on-primary`、`surface`、`on-surface`、`outline`、`transparent`

支持的属性：

| 属性 | 作用 |
| --- | --- |
| `--keyboard-background` | 键盘面板背景色，可带 alpha |
| `--keyboard-background-opacity` | 只修改面板背景的透明度 |
| `--keyboard-opacity` | 整个键盘（背景、按键、文字）的整体透明度 |
| `--key-opacity` | 所有按键填充的透明度，不影响文字 |
| `--keyboard-radius` | 面板圆角 |
| `--keyboard-border-width` | 最外侧边框宽度；设为 `0px` 可关闭 |
| `--keyboard-border-color` | 最外侧边框颜色 |
| `--key-radius` | 按键圆角 |
| `--key-border-width` | 按键边框宽度；默认 `1px` |
| `--key-border-color` | 按键边框颜色 |
| `--key-background` | 普通按键背景 |
| `--key-text` | 普通按键文字颜色 |
| `--key-pressed-background` | 普通按键按下时的背景 |
| `--key-function-background` | 功能键背景 |
| `--key-function-text` | 功能键文字颜色 |
| `--key-function-pressed-background` | 功能键按下时的背景 |
| `--key-pressed-text` | 普通键按下时的文字颜色 |
| `--key-function-pressed-text` | 功能键按下时的文字颜色 |
| `--key-selected-background` | 选中状态（Shift/Caps 等）背景 |
| `--key-selected-text` | 选中状态文字颜色 |
| `--font-family` | 键盘文字字体 |
| `--font-size` | 键盘文字字号（逻辑像素） |
| `--font-rendering` | `outline`（默认）或 `bitmap` 点阵渲染模式 |
| `--font-weight` | `normal`、`bold` 或 100–900；点阵模式下 bold 使用原生点阵像素加粗 |
| `--icon-rendering` | `tabler`（默认，使用 Noctalia 图标字体）或 `bitmap`（使用点阵字体符号） |
| `--icon-size` | 图标字号（逻辑像素），默认 `22` |

例如背景透明度 `0.6`、按键透明度 `0.6`、外边框 `2px`：

```css
:root {
  --keyboard-background-opacity: 0.6;
  --key-opacity: 0.6;
  --keyboard-border-width: 2px;
}
```

未声明的属性继续使用从 Noctalia 动态派生的 Gboard 配色。这个文件不经过 Nix 求值，保存后运行中的键盘会自动重新加载。

### 整体按键配色

`style.css` 中的全局属性就是整套键盘的配色入口；下面的属性会作用于所有按键，单键覆盖在其后生效：

```css
:root {
  --keyboard-background: #1b1d21;
  --keyboard-border-color: #3a3d44;

  --key-background: #2a2c31;
  --key-text: #e3e5ea;
  --key-pressed-background: #454a55;
  --key-pressed-text: #f5f6fa;

  --key-function-background: #343945;
  --key-function-text: #dfe3ec;
  --key-function-pressed-background: #4c5565;
  --key-function-pressed-text: #f5f6fa;

  --key-selected-background: #aebbd8;
  --key-selected-text: #1b2231;

  --key-border-width: 1px;
  --key-border-color: #3a3d44;
}
```

内置默认外观：面板背景透明度 `1`、按键透明度 `1`、面板圆角 `13`、按键圆角 `8`、面板边框 `1px`、按键边框 `1px`、Tabler 图标、图标字号 `22`。普通键和功能键共用同一个 `surface` 背景；如果想让 Tab 等功能键再次和字母键区分，只需设置 `--key-function-background`（以及对应的文字、按下颜色）。按键边框默认开启，可用 `--key-border-width: 0px` 关闭。颜色继续支持 `#rgb`/`#rrggbb`/`rgba()` 和 `background`、`primary` 等内置角色名。

### 每个按键单独配色

除了全局的 `--key-*` 属性，还可以按按键 ID 覆盖单个按键的颜色：

```css
--key-<id>-background
--key-<id>-text
--key-<id>-pressed-background
--key-<id>-pressed-text
--key-<id>-selected-background
--key-<id>-selected-text
--key-<id>-border-color
--key-<id>-border-width
```

常见的 ID：

- 字母和数字：`q`、`w`、`1`、`0` 等
- 命名键：`tab`、`esc`、`caps`、`shift`、`ctrl`、`alt`、`super`、`space`、`enter`、`backspace`、`del`、`capture`、`reserve`、`hide`、`pgup`、`pgdn`、`home`、`end`、`f1`–`f12`、`symbols`、`abc`、`123`、`ime`
- 方向键：`left`、`up`、`down`、`right`
- 符号键用英文名称：`grave`、`tilde`、`minus`、`equal`、`bracket-left`、`bracket-right`、`backslash`、`semicolon`、`apostrophe`、`comma`、`period`、`slash`、`exclam`、`at`、`hash`、`dollar`、`percent`、`caret`、`ampersand`、`asterisk`、`paren-left`、`paren-right`、`underscore`、`plus`、`brace-left`、`brace-right`、`pipe`、`colon`、`quotedbl`、`less`、`greater`、`question`

例如：

```css
:root {
  --key-q-background: #c83c3c;
  --key-q-text: #ffffff;
  --key-tab-background: #3c8a5a;
  --key-space-background: #3c5a9a;
  --key-shift-selected-background: #c3c6d4;
  --key-shift-selected-text: #2c303b;
  --key-enter-border-color: #c3c6d4;
}
```

同一个 `--key-<id>-*` 覆盖会作用于所有同名按键；例如左右两个 `Ctrl` 共用 `ctrl`。未设置的项继续使用全局颜色。`--key-<id>-border-width` 可直接覆盖单个按键的边框宽度，`--key-<id>-border-color` 设置其颜色；按键边框默认 `1px`。`selected-*` 只在 Shift/Caps/Ctrl/Alt/Super/Reserve 等选中状态生效。

### 深色和浅色两套配色

键盘支持基础的 `style.css` 加上按当前深浅主题选择的覆盖文件：

```text
~/.config/tb321fu/keypad/style.css          # 共享基础配置
~/.config/tb321fu/keypad/style-dark.css     # 当前 Noctalia 配色为深色时追加
~/.config/tb321fu/keypad/style-light.css    # 当前 Noctalia 配色为浅色时追加
```

`style-dark.css` / `style-light.css` 会在 `style.css` 之后解析，因此可以覆盖任意全局颜色和 `--key-<id>-*` 单键颜色。主题由 Noctalia 配色文件的 `Colors:View` 背景亮度决定，和键盘自动派生配色使用同一判断；主题切换后会自动重新加载。

例如：

```css
/* style-dark.css */
:root {
  --keyboard-background: #1e1f24;
  --key-function-background: #344957;
  --key-q-background: #8a2b2b;
  --key-q-text: #ffffff;
}
```

```css
/* style-light.css */
:root {
  --keyboard-background: #f4f4f6;
  --key-function-background: #d6e2ea;
  --key-q-background: #2b8a2b;
  --key-q-text: #ffffff;
}
```

只写需要覆盖的属性即可，未设置的部分继续使用 `style.css` 和 Noctalia 动态配色。两个主题文件都是可选的；文件变化会触发重新加载。

## 点阵字体和加粗

点阵字体需要按原生点阵像素渲染，不能做非整数倍缩放。键盘的 `--font-rendering: bitmap` 模式模拟 GTK/Qt 的处理方式：

- 从字体安装的 bitmap strikes 中选择与 `--font-size`（逻辑像素）最接近的原生尺寸；
- 使用 `CAIRO_FILTER_NEAREST` 按输出 `scale`（当前主机为 2x，1x 也适用）整数倍放大；
- 在 CPU 侧生成原生字形的 A8 mask 后按整数倍复制，不进行插值，因此 1x 和 2x 都能保持点阵像素；
- 没有 bitmap strike 的字体自动回退到普通 outline 文字。

例如 WenQuanYi 的点阵 family 原生档位是 `13/15/16px`。设置 `--font-size: 16px` 时，1x 输出为 16px 点阵，2x 输出为 32px 点阵（每个点变成 2×2 个物理像素）。设置为 `20px` 会吸附到最近的 `16px` 原生档位。

如果字体本身提供 bold 点阵档位，`--font-weight: bold` 会优先使用真实 bold 点阵；没有 bold 点阵时，会对原生点阵做 1 个原生像素的水平加粗，再按输出 scale 放大。普通 outline 字体仍由 Pango 选择 bold 字重或合成粗体。图标字体不受影响。

```css
:root {
  --font-family: "WenQuanYi WenQuanYi Bitmap Song";
  --font-size: 16px;
  --font-rendering: bitmap;
  --font-weight: bold;
}
```

普通字母、数字和符号键继续使用文字标签；`Reserve`、`Capture`、`Super`、`Hide`、`Backspace`、`Enter`、`Shift`、`IME` 使用 Noctalia Tabler 图标，找不到图标时回退到文字标签。方向键仍保留 `← ↑ ↓ →`。

默认配色使用 Noctalia 插件时期的按钮风格：面板为 `surface` 加面板透明度，按键使用 `surface` 与 `onSurface` 的 14% 混色（深色主题比面板浅，浅色主题比面板深），按下和选中状态为 `primary` / `onPrimary`。按键边框默认 `1px`，可用 `--key-border-width: 0px` 关闭，也可用 `--key-border-color` 或单键属性自定义；需要区分 Tab 等功能键时，可以用单键覆盖或全局 `--key-function-*` 属性。

## 配色和字体来源

键盘读取：

- `~/.local/share/color-schemes/noctalia.colors`：Noctalia 配色
- `~/.local/state/noctalia/settings.toml`：面板边框、圆角、字体等设置

这些文件变化时会触发重新加载。键盘本身不会修改 Noctalia 设置。

## 预留、overlay 和模糊

### 预留模式

键盘底部有一个 `预留` 键，用于切换是否保留底部 336px 空间：

- 预留：`exclusive_zone = 336`
- 非预留：`exclusive_zone = 0`
- 选择保存在 `~/.local/state/noctalia/tb321fu-keypad-reserve`，内容为 `1` 或 `0`

### overlay 自动切换

键盘通过 UMBRIEL 的 `layers` IPC 监听 layer surface，只把以下 namespace 视为需要强制非预留 overlay 的面板：

- `noctalia-panel`
- `noctalia-attached-panel`
- `vicinae`

OSD、通知、Fcitx、tooltip 等临时 surface 不会触发模式切换。检测到这些面板时键盘进入 `overlay` 且不预留；面板关闭后回到 `top` 并按用户的预留选择决定 exclusive zone。

如果当前有可见的真实全屏窗口（UMBRIEL 窗口状态中的 `fullscreen = true`），键盘也会强制进入 `overlay` 并取消预留，避免 top 层被全屏窗口覆盖；退出全屏后恢复原来的 top/预留行为。`windowed_fullscreen` 不视为真实全屏。每次显示键盘都会重新创建 layer surface，确保在全屏或其他 layer surface 存在时仍能可靠拿到 configure 并映射。

### 模糊和动画

独立键盘的 layer namespace 是 `tb321fu-keypad`。对应的 UMBRIEL layer rule 在 `hosts/tb321fu/desktop/umbriel/layer-rules.nix` 中，使用：

- `blur = true`
- `blur_ignore_alpha = 0.5`
- `blur_optimized = false`
- `blur_popups = true`

动画使用 UMBRIEL 的全局 `animation.layers` fade，持续 200ms。键盘客户端不进行逐帧重绘；UMBRIEL 只支持全局 layer 动画，因此这个设置也会作用于 TB321FU 上的其他 layer surface。键盘不依赖 UMBRIEL 的源码补丁。

普通字母、数字、符号、功能键和方向键继续使用文字标签，方向键保留 `← ↑ ↓ →`。`Reserve`、`Capture`、`Super`、`Hide`、`Backspace`、`Enter`、`Shift`、`IME` 使用 Noctalia Tabler 图标；图标通过 `KeyDef::icon` 指定，集中在 `pkgs/tb321fu/keypad/main.cpp` 的 `buildRows()` 与 `iconCodepoint()` 中维护。

图标大小由 `--icon-size` 控制，默认 `22`。在 `bitmap` 图标渲染模式下，未提供点阵符号的图标会回退到文字标签。

## 键盘输入

独立键盘通过 `/dev/uinput` 创建名为 `tb321fu-keypad` 的虚拟键盘，不依赖 ydotool。对应主机配置已启用：

```nix
hardware.uinput.enable = true;
```

当前用户还需要拥有 `/dev/uinput` 的读写权限；本机已经配置。

按键使用 UMBRIEL 的系统输入重复设置产生长按重复；键盘本身不需要额外定时器。物理键位、修饰键组合和动作逻辑在 `pkgs/tb321fu/keypad/main.cpp` 的 `buildRows()` 和相关 `pressCode()` 逻辑中维护。

## 修改后验证

修改键盘包或主机配置后，至少执行：

```sh
cd ~/.config/aohg-nixos/system
nix eval --raw --file default.nix \
  'nixosConfigurations.tb321fu.config.system.build.toplevel.drvPath'
nrs build
```

确认需要正式启用时再执行 `nrs switch`，或者 `nrs boot` 后重启。当前版本使用 UMBRIEL 的 layer fade 和 layer rule；没有修改 UMBRIEL 源码。

## 已知限制和兼容项

- 锁屏键盘仍由旧 Noctalia 插件负责。UMBRIEL 的 `ext-session-lock` 会覆盖普通 layer-shell surface，独立键盘无法显示在锁屏之上；不要删除 `modules/tb321fu/desktop/tb321fu-noctalia-keypad.nix` 或 Noctalia 插件，否则锁屏键盘会失效。
- 键盘不接收 Wayland 键盘焦点，只通过触摸或指针点击按键；它不会弹出文本输入框，也不集成 Fcitx5 虚拟键盘。
- CSS 是自定义属性子集，不是完整 CSS 选择器、阴影或滤镜语法。
- UMBRIEL layer 动画只有 fade；当前没有上下滑动动画，也没有 UMBRIEL 源码补丁。
