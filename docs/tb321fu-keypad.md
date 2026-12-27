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
| `--key-border-width` | 按键边框宽度；默认 `0px` |
| `--key-border-color` | 按键边框颜色 |
| `--key-background` | 普通按键背景 |
| `--key-text` | 普通按键文字颜色 |
| `--key-pressed-background` | 普通按键按下时的背景 |
| `--key-function-background` | 功能键背景 |
| `--key-function-text` | 功能键文字颜色 |
| `--key-function-pressed-background` | 功能键按下时的背景 |
| `--key-selected-background` | 选中状态（Shift/Caps 等）背景 |
| `--key-selected-text` | 选中状态文字颜色 |
| `--font-family` | 键盘文字字体 |
| `--font-size` | 键盘文字字号 |

例如背景透明度 `0.6`、按键透明度 `0.6`、外边框 `2px`：

```css
:root {
  --keyboard-background-opacity: 0.6;
  --key-opacity: 0.6;
  --keyboard-border-width: 2px;
}
```

未声明的属性继续使用从 Noctalia 动态派生的 Gboard 配色。这个文件不经过 Nix 求值，保存后运行中的键盘会自动重新加载。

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

### 模糊和动画

独立键盘的 layer namespace 是 `tb321fu-keypad`。对应的 UMBRIEL layer rule 在 `hosts/tb321fu/desktop/umbriel/layer-rules.nix` 中，使用：

- `blur = true`
- `blur_ignore_alpha = 0.5`
- `blur_optimized = false`
- `blur_popups = true`

动画使用 UMBRIEL 的全局 `animation.layers` fade，持续 200ms。键盘客户端不进行逐帧重绘；UMBRIEL 只支持全局 layer 动画，因此这个设置也会作用于 TB321FU 上的其他 layer surface。键盘不依赖 UMBRIEL 的源码补丁。

## 图标

图标使用 Noctalia 的 `noctalia-tabler.ttf` 字体，字体文件随键盘包安装到 `share/tb321fu-keypad/noctalia-tabler.ttf`，运行时相对于可执行文件加载。

当前图标映射：

| 按键 | 图标名 | 字符 |
| --- | --- | --- |
| `Super` | `brand-windows` | U+ECD8 |
| `预留` | `layout-bottombar` | U+EAD3 |
| `截屏` | `screenshot` | U+F201 |
| `隐藏` | `keyboard-hide` | U+EC7E |

图标字号当前为 22。图标颜色跟随按键文字颜色。图标字体加载失败时会回退为原来的文字标签。

要更换图标，需要在 `pkgs/tb321fu/keypad/main.cpp` 中同时修改：

- `KeyDef` 的 `icon` 名称；
- `iconCodepoint()` 中的名称到 Unicode 码点映射。

码点可以参考 Noctalia 包中的 `share/noctalia/assets/fonts/tabler.json`。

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
