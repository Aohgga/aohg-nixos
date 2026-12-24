# dinit-chimera 与 framework 对照

对照对象：

- **dinit-chimera**：`chimera-linux/dinit-chimera`（此前对照 commit `da21507`）。
- **framework**：本仓库 `system/framework` 中的 dinit 系统实现和 NixOS 模块。

两者不能直接共享服务文件：chimera 是发行版级服务套件，framework 是 Nix 模块生成 dinit 服务的实现；这里只对照设计边界。

## 定位

| 维度 | dinit-chimera | framework |
| --- | --- | --- |
| 形态 | 发行版服务文件、脚本、targets | Nix 模块，把选项渲染成 dinit 服务/任务文件 |
| 用户空间 | musl、BSD 工具链 | nixpkgs（glibc） |
| 目标 | 裸机发行版 | NixOS 裸机系统，dinit 替代 systemd |

## 启动入口与 early boot

| 维度 | dinit-chimera | framework |
| --- | --- | --- |
| boot 服务 | internal，依赖 system，读取 boot.d | internal，读取 `/etc/dinit.d/boot.d` |
| early 阶段 | 一组 early-* 服务 | initrd 脚本 + stage 2 的 early target/服务链 |
| 文件系统 | 覆盖 ext4/xfs/btrfs/zfs/lvm/luks 等 | 覆盖 tmpfs/ext4/xfs/btrfs/9p/bind；LUKS/LVM/ZFS 需要额外 stage-1 脚本 |
| 设备就绪 | early-devd/devsettle 等 | udev 服务和设备等待机制 |
| 文件系统工作 | early fs targets | `local-fs`、加载键盘、控制台、hwclock、sysctl、modprobe、hostname 等 |

## targets 与设备依赖

- framework 有 `early-*`、`login`、`network`、`time-sync` 等 target 和服务组。
- framework 提供简化的设备等待：`dinit.deviceWaits.<name>` 生成 `device-wait-<name>` 服务。
- 完整 udev 动态 `device@` 依赖需要 dinit 的 libdinitctl/devmon 能力；当前没有按设备动态依赖的实现。

## zram、tmpfiles、用户服务

| 维度 | dinit-chimera | framework |
| --- | --- | --- |
| zram/swap | zram-device 服务 + early prep | zram-swap 服务/任务；swap 由文件和任务管理 |
| tmpfiles | sd-tmpfiles，early 阶段执行 | systemd-tmpfiles，在 stage 2 执行 |
| 用户实例 | 外部 turnstile | 仓库内 turnstiled + PAM 集成 |
| 用户服务目录 | `~/.config/dinit.d` 等 | 仓库约定的 `/etc/dinit/user` 和用户目录 |
| 用户服务 | turnstile 管理 | turnstile 管理，另有本仓库的会话服务 |

## 日志、调试与关机

- 双方都支持通过内核 cmdline 调整 dinit 日志；framework 支持的部分参数见 `system/framework` 实现。
- framework 有 `dinit-health` 和 `boottime` 启动计时工具；CI/装机检查用 `scripts/check.sh`、`scripts/verify.sh`。
- 关机使用 `/etc/dinit/shutdown-hook`，并且有本仓库定制的 plymouth、VT guard、卸载和日志逻辑。具体行为以 `system/framework` 实现和运行日志为准。
- recovery/single 服务在 framework 中存在但默认关闭，需要手动启动。

## 差异与当前实现状态

已实现或已有对应：

- `network` / `time-sync` target。
- 常用 dinit cmdline 调试参数。
- 简化版设备等待和 recovery/single 入口。
- early target 链。
- 用户级健康检查和关机流程定制。

未实现或不完全相同：

- 完整 udev 动态 `device@` 依赖。
- LUKS/LVM/ZFS 的 initrd 支持。
- 与 chimera 完全一致的早期 tmpfiles、machine-id、cgroups 等独立 early 服务。
- 某些 systemd 专属能力（例如按设备授权、完整 cgroup 委托）。

## 使用边界

不要把 chimera 的服务文件直接复制到本仓库。需要新增 systemd 服务的替代实现时，先在 `system/framework` 或 `modules/` 提供 dinit 模块，再由 `config/` 或 `hosts/` 声明启用，并通过求值、框架测试和装机验证。
