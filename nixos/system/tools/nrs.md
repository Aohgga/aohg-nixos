# nrs 使用指南

`nrs` 是 `nixos-rebuild` + `nix-output-monitor`（nom）的包装，默认作用于本机配置。
配置不是 flake，`nrs` 内部用 `nixos-rebuild --file default.nix --attr
nixosConfigurations.<host>`。

- 配置目录：`$HOME/.config/aohg-nixos`
- 默认主机：当前 `hostname`（`Mech` / `Legion`）

## 基本用法

```sh
nrs                 # 构建并切换（默认 switch）
nrs boot            # 构建并设为下次启动
nrs test            # 构建并临时激活（不写 boot）
nrs build           # 只构建
nrs dry-activate    # 只模拟激活
```

额外参数会透传给 `nixos-rebuild`：

```sh
nrs build --print-out-paths
nrs switch --show-trace
```

## 维护命令

| 命令 | 作用 |
|---|---|
| `nrs update` | 更新 `.tack` 里钉住的依赖（`nix run nixpkgs#tack -- update`） |
| `nrs check` | 只求值不构建（`nix-instantiate default.nix -A …toplevel`） |
| `nrs help` | 显示用法 |

## 环境变量

| 变量 | 默认 | 作用 |
|---|---|---|
| `NRS_DIR` | `$HOME/.config/aohg-nixos` | 配置目录 |
| `NRS_HOST` | 当前 hostname | 目标主机 |
| `NRS_NOM=0` | 未设置 | 关闭 nom 渲染，直接输出原始日志 |

示例：

```sh
NRS_HOST=Legion nrs check
NRS_NOM=0 nrs build
```

## 工作流

### 日常切换

```sh
cd ~/.config/aohg-nixos
nrs
```

### 新增或删除依赖

```sh
tack add <名字> <url>     # 或直接改 .tack/pins.toml
nrs update
nrs check
nrs
```

要固定到某个提交，在 url 后面加 `?rev=<sha>`。

### 更新依赖

```sh
nrs update
nrs check
nrs
```

`nrs update` 会带上 `TACK_NIX_CONF_TOKENS=1`，让 tack 复用 nix.conf 里的 GitHub token
（agenix 解出来的 `/run/agenix/github-token`），避免匿名 API 配额被打满。

tack 本身取自 registry 的 nixpkgs（需要版本 ≥ 2，`.tack` 的格式是 2.x 写的）；仓库钉的
nixpkgs 里只有 0.1.1，不能用它跑 update。

## 补全

- **fish**：`nrs <Tab>` 会列出子命令，并在右侧显示中文说明。
- **bash**：`nrs <Tab>` 只列出候选，没有说明——bash 的补全列表本身不支持在候选后显示描述。

## 注意

- `switch` / `boot` / `test` / `build` / `dry-activate` 会先执行 `sudo -v`，密码提示不会被管道吞掉。
- `update` / `check` 不需要 sudo。
- 不是 flake，Nix 直接读工作区：新文件不用 `git add` 也能求值，但提交前记得加进去。
