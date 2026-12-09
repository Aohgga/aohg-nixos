# nrs 使用指南

`nrs` 是 `nixos-rebuild` + `nix-output-monitor`（nom）的包装，默认作用于本机配置。
配置不是 flake，`nrs` 内部用 `nixos-rebuild --file default.nix --attr
nixosConfigurations.<host>`。

- 配置目录：`$HOME/.config/aohg-nixos/systemd`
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
| `nrs update` | 更新 `.tack` 依赖和四个本地包，最后跑一次求值检测 |
| `nrs bump` | 检查本地包的上游版本，有新版本才更新版本号和哈希 |
| `nrs check` | 只求值不构建（`nix-instantiate default.nix -A …toplevel`） |
| `nrs verify` | 激活后自检：hjem 链接、desktop Exec、持久化根、断链、单元 |
| `nrs diff` | 构建新系统到 store（不切换），和当前系统比包集合变化 |
| `nrs rollback` | 回滚到上一代 |
| `nrs generations` | 列出系统代际 |
| `nrs gc` | 删除旧代际（保留 5 个）并回收 14 天前的 store |
| `nrs doctor` | 检查环境：配置目录、主机、git、磁盘、secrets、持久化根、代理 |
| `nrs help` | 显示用法 |

### 本地包的版本

需要跟上游版本走的包列在 `pkgs/updatable.txt`（一行一个，当前 bookokrat、glide、
go-musicfox、helium、zen-browser），`nrs update` / `nrs bump` 运行时读取，改列表不需要
重建 nrs；其余 `pkgs/` 里的包按需手动改。新增可更新包时，同时把它加进
`scripts/update-pkgs.nix` 的入口。`nrs bump` 对列表里的包依次跑 `nix-update`，它先查上游 releases，
**没有新版本就直接退出，不下载源码、不碰文件**；有新版本才更新 `version`、`src` 的
hash 和 `vendorHash`，改完打印 `git diff --stat`，不自动提交。

更新过的包还会再跑一次 `nix-instantiate`，只求值不构建，确认新版本下依赖仍能解析；
失败会标 `[✗]` 并让命令返回非零。没有新版本时不会走到这一步。

本地包有更新时（`nrs bump`，或 `nrs update` 里的 bump 阶段），会对整份配置再跑一次
求值检测（`── 求值检测 ──`）；只更新 `.tack` 依赖不触发。`NRS_DIFF=1` 时 bump 后
显示完整 `git diff`，默认只显示 `--stat`。

```sh
nrs bump                # 四个都检查
nrs bump helium         # 只检查一个
```

`nrs update` 会在 tack 的输出后用一条 `── 本地包 ──` 横线分隔本地包结果；`nrs bump`
单独跑时不打印这个标题，直接一行一个包。没有新版本时只有 `[✓]` 行，有新版本才打印
`[↑]` 和最终的 `git diff --stat`：

```
[✓] bookokrat 0.3.14（最新）
[✓] glide 0.1.66a（最新）
[✓] go-musicfox 5.2.1（最新）
[✓] helium 0.22.5.1（最新）
[↑] zen-browser 1.25b → 1.26b
── 依赖检测（只求值，不构建）──
[✓] zen-browser 依赖可解析
 1 file changed, 1 insertion(+), 1 deletion(-)
```

`nix-update` 用 `-f scripts/update-pkgs.nix`：它会把 `-f` 指向的文件当函数调用，根目录
的 `default.nix` 返回的是 attrset，不能直接用；入口里只放这四个包，`glide` 和
`zen-browser` 取 unwrapped 的版本，否则 `meta.position` 落在 `wrapFirefox` 里，改不到
本仓库的文件。

## 环境变量

| 变量 | 默认 | 作用 |
|---|---|---|
| `NRS_DIR` | `$HOME/.config/aohg-nixos/systemd` | 配置目录 |
| `NRS_HOST` | 当前 hostname | 目标主机 |
| `NRS_NOM=0` | 未设置 | 关闭 nom 渲染，直接输出原始日志 |
| `NRS_DIFF=1` | 未设置 | bump 后显示完整 diff（默认只显示 `--stat`） |

示例：

```sh
NRS_HOST=Legion nrs check
NRS_NOM=0 nrs build
```

## 工作流

### 日常切换

```sh
cd ~/.config/aohg-nixos/systemd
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

### 切换后自检

```sh
nrs
nrs verify
```

### 回滚和清理

```sh
nrs rollback        # 回上一代
nrs generations     # 看所有代际
nrs gc              # 保留最近 5 代，删 14 天前的 store
```

`nrs update` 会带上 `TACK_NIX_CONF_TOKENS=1`，让 tack 复用 nix.conf 里的 GitHub token
（agenix 解出来的 `/run/agenix/github-token`），避免匿名 API 配额被打满。

tack 取自 `nrs` 的 `runtimeInputs`（钉住的 nixpkgs 里带的版本，需要 ≥ 2，`.tack` 的格式
是 2.x 写的）。

## 补全

- **fish**：`nrs <Tab>` 列出子命令（带说明）；`nrs bump <Tab>` 列出 `pkgs/updatable.txt` 里的包。
- **bash**：`nrs <Tab>` 列出子命令；`nrs bump <Tab>` 列出 `pkgs/updatable.txt` 里的包。bash 的补全列表本身不支持在候选后显示描述。

## 注意

- `switch` / `boot` / `test` / `build` / `dry-activate` 会先执行 `sudo -v`，密码提示不会被管道吞掉。
- `update` / `check` / `verify` / `doctor` 不需要 sudo。
- `nrs --version` 显示当前配置目录的 HEAD 短 hash。
- 不是 flake，Nix 直接读工作区：新文件不用 `git add` 也能求值，但提交前记得加进去。
