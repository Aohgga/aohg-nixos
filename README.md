# aohg-nixos

两台机器（**Legion**、**Mech**）的 NixOS 配置，系统以 **dinit** 作为 PID 1，不使用 systemd。

整个仓库分为三层：

| 层 | 位置 | 内容 |
|---|---|---|
| 框架 | `framework/` | dinit 本体，以及改写成 dinit 服务的 NixOS 模块（udev、elogind、greetd、NetworkManager、plymouth、nvidia…），提供系统构建入口、每个服务的 dinit 描述和系统选项 |
| 共享配置 | `nixos/` | 两台机器共用的系统与用户配置：服务、桌面、主题、持久化、应用 |
| 机器差异 | `hosts/Legion/`、`hosts/Mech/` | hostName、分区、硬件、字体、屏幕布局、本机包、nrs profile |
| 构建入口 | `profiles/system.nix` | 把系统打包成 UKI、bzImage、initrd 和 systemd-boot 启动项 |
| 包与密文 | `pkgs/`、`secrets/` | 包 overlay（zen、helium、bookokrat、mpv 脚本等）、agenix 密文 |

依赖版本钉在 `.tack/`（`pins.toml` + `pins.lock.json`，用 `tack update` 维护）。根目录
`default.nix` 负责 `import ./.tack` 并交给 `outputs.nix`，后者给出
`nixosConfigurations.{Legion,Mech}` 和 `packages.x86_64-linux.{legion,legion-console,mech,mech-console}`。

## 构建与安装

```sh
# 系统（toplevel）
nix-build default.nix -A nixosConfigurations.Legion.config.system.build.toplevel -o result-sys

# 启动文件（UKI + bzImage + initrd + loader entry）
nix-build default.nix -A packages.x86_64-linux.legion -o result

# 构建 + 安装启动项 + 注册 generation，然后重启
./result-sys/sw/bin/nrs boot-uki
sudo reboot
```

`nrs` 是这套系统的 nixos-rebuild：

| 命令 | 作用 |
|---|---|
| `nrs build` | 只构建启动文件 |
| `nrs boot` | 构建并安装为新的启动项（bzImage / initrd 形式） |
| `nrs boot-uki` | 构建并安装为新的启动项（UKI 单个 .efi） |
| `nrs switch` | 构建 + 安装 + 立即切换 + 重启有变化的服务 |
| `nrs list` | 列出已安装的 generation 和 loader 默认项 |
| `nrs rollback` | 把 loader 指回上一个 generation |

改动 = 构建 + 安装 + 重启；没有 systemd，也就没有 live switch。构建日志默认用 `nom`
渲染（`NRS_NOM=0` 关闭）；`REPO` 默认当前目录，`PROFILE` 默认 Legion 的 dsh profile。

## 目录

```
default.nix / outputs.nix       入口和 outputs
.tack/                          依赖清单与锁定
framework/                      dinit 与 NixOS 模块的移植版
nixos/
  default.nix                   共享模块列表
  apps/<大类>/<app>.nix         应用的包 + 它的 hjem 配置（同一个文件）
  desktop/
    umbriel.nix + umbriel/      umbriel 用户配置（布局、键位、外观、窗口规则）
    display/umbriel.nix         系统侧的 umbriel / noctalia 服务
    input/                      输入法、wl-kbptr
    session/                    umbriel / noctalia / noctalia-greeter 的包与 greeter 命令
    theme/theme.nix             主题：系统级 GTK/Qt + 用户级 noctalia 模板
  system/
    audio/ bluetooth/ boot/ core/ health/ locale/ logging/ network/ nix/
    persistence/ power/ security/ ssh/ time/ tools/ users/
  home.nix                      hjem 接线（用户、家目录、umbriel 的 hjem 模块）
hosts/Legion/  hosts/Mech/
  default.nix                   hostName 与 import 列表
  nixos/{system,hardware,desktop,apps}/   机器差异
  packages/  profiles/          本机包、nrs 的 profile
profiles/system.nix             共用的 UKI / 启动项构建器
pkgs/ patches/ scripts/ secrets/
STATUS.md                       状态、验证清单、未完成项
docs/                           迁移对比等文档
```

## 系统行为

- **启动**：systemd-boot 菜单里的条目由 `nrs` 生成，格式与 NixOS 一致
  （`title NixOS (Generation N … built on …)`、`version` 裸数字、`machine-id`、
  `sort-key`）。每次安装有自己的 `generation`，菜单按 sort-key 只显示最新一代，
  清理时保留最近 5 代。UKI 的 cmdline 来自 `boot.kernelParams`，其中包含
  `nvidia-drm.modeset=1`；内核用 `linuxPackages_latest`。
- **持久化**：`aohg.persistence.{system,home}.{directories,files}` 声明需要保留的路径，
  由共享模块从 `/persistent`（Legion）或 `/persist-home`（Mech）bind mount 过来；
  btrfs 子卷重置（`aohg.persistence.btrfs.wipe`）在 initrd 挂 root 之前执行。
  Legion 的根和 home 是 tmpfs，Mech 的是 btrfs 子卷。
- **图形**：NVIDIA 走闭源驱动 + modeset，Intel 用 iHD 做 VA-API，Vulkan 走 dGPU 硬解；
  图形会话的环境变量通过 pam_env 下发（`LD_LIBRARY_PATH`、`LIBVA_DRIVER_NAME`、
  GTK/Qt 变量）。
- **应用**：`nixos/apps/<大类>/<app>.nix` 里同时写 `environment.systemPackages` 和这个
  应用的 hjem 配置；主题相关的包集中在 `nixos/desktop/theme/theme.nix`。
- **服务**：全部是 dinit 服务（boot 目标下 47 个），用户服务由 dinit 用户实例
  （turnstile）管理；没有 systemd 的 journald/logind/resolved，对应使用
  syslogd、elogind、resolvconf。

## 检查

```sh
scripts/check.sh
```

检查常用命令是否存在、cmdline 有没有 `nvidia-drm.modeset=1`、`/run/opengl-driver`、
pam_env 里的 `LD_LIBRARY_PATH` / `LIBVA_DRIVER_NAME`、用户的 dbus 与 gcr-ssh-agent
socket、以及 dinit-health 日志。

状态与未完成项见 [STATUS.md](./STATUS.md)；systemd 与 dinit 的逐项对比见
[docs/migration-systemd-to-dinit.md](./docs/migration-systemd-to-dinit.md)。
