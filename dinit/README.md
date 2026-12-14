# aohg-nixos

> 两套配置都可以日用。当前 **Mech 运行这套 dinit 版**（PID 1 是 dinit）；仓库根目录
> `systemd/` 下是另一套完整实现，保留作回退。

两台机器（**Legion**、**Mech**）的 NixOS 配置，系统以 **dinit** 作为 PID 1，不使用 systemd。

整个仓库分为五类：

| 层 | 位置 | 内容 |
|---|---|---|
| 框架 | `framework/` | dinit 本体，以及改写成 dinit 服务的 NixOS 模块（udev、elogind、greetd、NetworkManager、plymouth、nvidia…），提供系统构建入口、每个服务的 dinit 描述和系统选项 |
| 共享配置 | `config/` | 两台机器共用的系统配置：服务、桌面、主题、持久化、应用 |
| 本地模块 | `local/` | 仓库自己的模块：用户、home 文件部署、XDG 目录、主题/输入法/会话、`services/` 自定义服务（`aohg.services.*`，与上游 `services.*` 区分） |
| 机器差异 | `hosts/Legion/`、`hosts/Mech/` | hostName、分区、硬件、字体、屏幕布局、本机包、nrs profile |
| 包与密文 | `pkgs/`、`secrets/` | 包 overlay（zen、helium、bookokrat、mpv 脚本等）、agenix 密文 |

`framework/` 是可复用的 dinit 系统实现和系统服务（包括仓库维护的 dsh-web、
dinit-health 等系统级能力）；`local/` 放仓库自己的 `aohg.*` 封装；`config/` 只放
两台机器共享的配置取值和系统组合。

`framework/` 与 `local/` 只定义模块和默认关闭的选项；模块不自动补依赖的 enable。
所有运行时程序、服务和会话的顶层开关只在 `config/startup/` 中声明，host 和
profile 入口只 import 对应清单。

## 封装原则

实现为了性能或具体工程约束可以复杂，但对外接口应简短、稳定、可理解。配置层只使用
公开选项；内部路径和拆分是模块实现细节，不影响不想读实现的人，想读细节的人可以
进入模块查看。比如 umbriel 公开的是 `programs.umbriel.enable` 和
`programs.umbriel.settings`，per-user 的 home 存储路径由
`local/desktop/umbriel-settings.nix` 封装。

依赖版本钉在 `.tack/`（`pins.toml` + `pins.lock.json`，用 `tack update` 维护）。根目录
`default.nix` 负责 `import ./.tack` 并交给 `outputs.nix`，后者给出
`nixosConfigurations.{Legion,Mech}` 和 `packages.x86_64-linux.{legion,legion-console,mech,mech-console}`。

## 构建与安装

```sh
# 系统（toplevel）
nix-build default.nix -A nixosConfigurations.Legion.config.system.build.toplevel -o result-sys

nix-build default.nix -A packages.x86_64-linux.legion -o result

# 构建 + 安装启动项 + 注册 generation，然后重启
./result-sys/sw/bin/nrs boot
sudo reboot
```

`nrs` 是这套系统的 nixos-rebuild：

| 命令 | 作用 |
|---|---|
| `nrs` / `nrs switch` | 构建 + 立即 activate + 重启有变化的服务，健康检查通过后提交 loader 默认项（非原子热切换，默认） |
| `nrs plan` | 构建并预览将启停/重启哪些服务（不激活） |
| `nrs build` | 只构建启动文件 |
| `nrs boot` | 构建并安装为新的 classic 启动项（bzImage / initrd）；重启后原子生效 |
| `nrs list` | 列出已安装的 generation、条目类型和 loader 默认项 |
| `nrs rollback [gen]` | 把 loader 指回上一代（或指定 generation） |
| `nrs generations` | 列出 nrs 历史和 system profile 代际 |
| `nrs diff` | 构建新系统并对比当前系统的包变化 |
| `nrs check` | 只求值配置，不构建 |
| `nrs verify` | 装机后自检（aohg.home、持久化、dinit 服务、plymouth 关机路径…） |
| `nrs update` | `tack update` + 更新 `pkgs/updatable.txt` 里的本地包 |
| `nrs bump [pkg…]` | 只更新本地包（`scripts/update-pkgs.nix`） |
| `nrs gc` | 清理旧 generation、`/boot/dinit` 和 store |
| `nrs doctor` | 检查环境（/boot 空间、secrets、挂载、代理、PID 1） |
| `nrs version` | 显示 nrs 版本、当前主机/profile |

`switch` 是尽力而为的热切换，不是原子更新：`activate` 立即改 `/etc`，变更的普通服务会
reload/restart，但 dbusd/elogind/polkitd/turnstiled/greetd/udevd/NetworkManager 不热重启，
内核/initrd 也要重启才生效。`switch` 先安装新 boot entry，但只有 activation、cgroup
树同步和 `dinit-health` 都通过后才提交 loader 默认项（`NRS_SKIP_HEALTH=1` 可跳过健康
检查）；失败时新 entry 已复制但不是默认项。完整原子性以一次启动为边界，使用 `nrs boot` +
`sudo reboot`。细节和后续增强见 [docs/atomic-updates.md](docs/atomic-updates.md)。
构建日志默认用 `nom`
渲染（`NRS_NOM=0` 关闭）；默认目录是 `~/.config/aohg-nixos/dinit`（`REPO`/`NRS_DIR` 覆盖），
profile 按主机自动选 `./hosts/<主机>/profiles/dsh.nix`（`NRS_HOST`、`NRS_VARIANT=console`、
`PROFILE` 可覆盖），`/boot` 保留最近 5 代（`NRS_KEEP`）。fish/bash 补全会随系统安装。

## 目录

```
default.nix / outputs.nix       入口和 outputs
.tack/                          依赖清单与锁定
framework/                      dinit 与 NixOS 模块的移植版
  modules/
  tests/
  flake.nix default.nix
local/                          本地模块（user/home/xdg/desktop/services）
config/
  default.nix                   共享模块列表
  startup/                      运行时启动清单（base/legion/mech/dsh/console-*）
  apps/<大类>/<app>.nix         应用的包 + 配置片段
  apps/<大类>/<app>/            应用补丁或资源（若有）
  desktop/
    display/umbriel.nix + display/umbriel/   umbriel 系统配置 + 用户配置片段
    input/                      输入法、wl-kbptr
    theme/theme.nix             主题取值
  system/
    boot/ core/ health/ locale/ logging/ network/ nix/
    persistence/ security/ ssh/ time/ tools/ users/
hosts/Legion/  hosts/Mech/
  default.nix                   hostName 与 import 列表
  config/{system,hardware,desktop,apps,services}/  机器差异（硬件配置只写这里）
  packages/  profiles/          本机包、nrs 的 profile
pkgs/ scripts/ secrets/ profiles/system.nix
STATUS.md  AGENTS.md  README.md
docs/                           迁移对比等文档
```

## 系统行为

- **启动**：systemd-boot 菜单里的条目由 `nrs` 生成，格式与 NixOS 一致
  （`title NixOS (Generation N … built on …)`、`version` 裸数字、`machine-id`、
  `sort-key`）。每次安装有自己的 `generation`，菜单按 sort-key 只显示最新一代，
  `nvidia-drm.modeset=1`；内核用 `linuxPackages_latest`。
- **持久化**：由各自的应用/系统模块用 `aohg.persistence.{system,home}.{directories,files}`
  登记需要保留的路径（应用模块管自己的目录，host 只放主机级条目），
  由共享模块从 `/persistent`（Legion）或 `/persist-home`（Mech）bind mount 过来；
  btrfs 子卷重置（`aohg.persistence.btrfs.wipe`）在 initrd 挂 root 之前执行。
  Legion 的根和 home 是 tmpfs，Mech 的是 btrfs 子卷。
- **图形**：NVIDIA 走闭源驱动 + modeset，Intel 用 iHD 做 VA-API，Vulkan 走 dGPU 硬解；
  图形会话的环境变量通过 pam_env 下发（`LD_LIBRARY_PATH`、`LIBVA_DRIVER_NAME`、
  GTK/Qt 变量）。
- **关机**：`plymouth-shutdown` 不在 `boot.d` 里，而是 greetd 的硬依赖——dinit 关机时
  greetd 一停它就跟着停，stop-command 在 rollback 开头就接管屏幕：先 `dmesg -n 1`，
  再 SIGKILL 持有 DRM 的合成器（不优雅退出，避免 wlroots 把 VT 切回 KD_TEXT 后
  fbcon 重绘出文字），清空 VT 缓冲并启动 shutdown splash。dinit 的 shutdown helper
  随后会杀掉这个 splash，`/etc/dinit/shutdown-hook` 再把它重新拉起来，一直覆盖到
  poweroff/reboot。调试日志：`/persistent/shutdown-splash.log`。
- **应用**：`config/apps/<大类>/<app>.nix` 里写应用的包和它的配置片段；
  主用户的 home 文件配置写 `aohg.home.files` / `aohg.home.xdg.*`，由 `local/home.nix`
  部署；多用户才用 `aohg.home.users.<user>`。
- **服务**：全部是 dinit 服务（当前 boot 目标由 `boot.d` 决定），用户服务由 dinit 用户实例
  （turnstile）管理；没有 systemd 的 journald/logind/resolved，对应使用
  syslogd、elogind、resolvconf。服务声明全部直接写 dinit-service(5) 原生键
  （`type`、`command`、`depends-on`、`log-type` 等），模块、config、hosts 一致。
- **启动声明**：运行时程序、服务和会话是否启动，以 `config/startup/` 为唯一顶层
  声明处；`base` 共享，`legion`/`mech` 主机专属，`dsh`/`console-*` profile 专属。
  模块不默认打开程序或服务，也不替配置层补依赖。
- **SSH**：`sshd` 是普通 dinit 服务（框架早期漏掉了它，之前虽然
  `services.openssh.enable = true` 但根本没监听）。只允许公钥登录，主机密钥
  持久化在 `/persistent/var/lib/sshd`，nftables 放行 tcp/22。

## 检查

```sh
scripts/check.sh        # 快速运行时检查（命令、cmdline、图形环境、健康日志）
scripts/verify.sh       # 装机后完整自检；也可以 nrs verify
```

`check.sh` 检查常用命令是否存在、cmdline 有没有 `nvidia-drm.modeset=1`、
`/run/opengl-driver`、pam_env 里的 `LD_LIBRARY_PATH` / `LIBVA_DRIVER_NAME`、用户的
dbus 与 gcr-ssh-agent socket、以及 dinit-health 日志。`verify.sh` 在此基础上再检查
aohg.home 部署的 home 链接、desktop `Exec`、fish 启动、持久化覆盖、dinit 用户服务、noctalia 渲染产物、
agenix 密文、nrs generation，以及 plymouth 关机路径（`plymouth-shutdown` 不在
`boot.d`、greetd 依赖它、shutdown hook 可执行）。

状态与未完成项见 [STATUS.md](./STATUS.md)；systemd 与 dinit 的逐项对比见
[docs/migration-systemd-to-dinit.md](./docs/migration-systemd-to-dinit.md)；升级与
回归顺序见 [docs/upgrades.md](./docs/upgrades.md)。
