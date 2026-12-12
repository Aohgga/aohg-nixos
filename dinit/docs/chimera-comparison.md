# dinit-chimera 与 framework 对照

对照对象：

- **dinit-chimera**：`chimera-linux/dinit-chimera`，commit `da21507`，151 个文件。
- **framework**：本仓库 `dinit/modules/framework/modules/dinit/`、`dinit/modules/framework/modules/filesystems/`、`dinit/nixos/`。

## 一、定位

| 维度 | dinit-chimera | framework |
| --- | --- | --- |
| 形态 | 发行版级服务套件：dinit 服务文件、脚本、targets | Nix 模块 + 服务生成：`dinit.services`/`dinit.tasks` 渲染成服务文件 |
| 用户空间 | chimera（musl、BSD 工具链） | nixpkgs（glibc） |
| 目标 | 裸机发行版 | NixOS 裸机系统（dinit 替代 systemd） |

文件不能直接搬，只能对照设计。

## 二、启动入口

| 维度 | dinit-chimera | framework |
| --- | --- | --- |
| `boot` 服务 | `internal`，`depends-on: system`，`waits-for.d: /etc/dinit.d/boot.d` | `internal`，`waits-for.d: /etc/dinit.d/boot.d`（`modules/dinit/default.nix:77`） |
| `system` 聚合服务 | 有：`depends-on: login.target`、`depends-on: network.target`、`waits-for.d: /usr/lib/dinit.d/boot.d` | 无聚合服务，任务组（`taskGroups`）承担早期一次性工作 |
| boot.d 约定 | `/etc/dinit.d/boot.d` 软链 | 相同（注释明确写 "the same convention KaOS/Chimera use"） |

## 三、early boot

| 维度 | dinit-chimera | framework |
| --- | --- | --- |
| 阶段 1 | 无独立 initrd 套件；early-* 服务在 stage 2 里跑 | `modules/dinit/initrd.nix`：kernel → shell `/init` → `switch_root` → dinit stage 2 |
| 支持的文件系统 | ext4/xfs/btrfs/zfs/lvm/luks/mdadm/dmraid/nfs 等，另有 early-cryptdisks | `initrd.nix`：tmpfs/ext4/xfs/btrfs/9p/bind；LUKS/LVM/ZFS 需额外的 stage-1 脚本 |
| early 服务数量 | `services/early-*` 约 30 个，外加 `early/` 下的 helpers 和 scripts | 早期工作集中在 initrd 脚本；stage 2 有 `local-fs`（mkdir + `mount -a`）、`loadkmap`、`console-setup`、`hwclock`、`sysctl`、`modprobe`、`hostname` 等服务 |
| 设备就绪 | `early-devd`、`early-devsettle`、`early-dev-trigger`、`early-devmon` | `udev` 服务（framework 内生成），有 drm-ready 之类本地服务 |
| tmpfs/cgroups/machine-id/net-lo | 各自独立 early 服务 | 没有对应独立服务；tmpfs 由 initrd 脚本处理，machine-id 交给 systemd-userdbd 等 |

## 四、targets

| dinit-chimera | framework |
| --- | --- |
| 15 个：`early-console.target`、`early-devices.target`、`early-fs-fstab.target`、`early-fs-local.target`、`early-fs-pre.target`、`early-keyboard.target`、`early-modules.target`、`early-prepare.target`、`early-root-rw.target`、`local.target`、`login.target`、`network.target`、`pre-local.target`、`pre-network.target`、`time-sync.target` | 有 `login-target`、`network.target`、`time-sync.target` 和 `early-*` 链（定义在 `services.nix`）；target 名用 kebab-case（`local-target`），部分服务仍直接写具体服务名 |

差异：framework 的 target 集合比 Chimera 少，但已有 early-*/login/network/time-sync 锚点；部分服务仍直接写具体服务名，新增/删除服务时要同步依赖。

## 五、设备依赖（device@）

| dinit-chimera | framework |
| --- | --- |
| `services/device` + `device@/dev/xxx` 依赖，由 `dinit-chimera-udev` 提供设备监控 | 没有 `device@` 语义（0 处）；udev 只负责把设备准备好，服务不能按设备依赖 |

## 六、zram / swap

| dinit-chimera | framework |
| --- | --- |
| `services/zram-device`：`scripted`，`depends-on: early-prepare.target`、`depends-on: early-devd`、`before: early-fs-pre.target` | `zram-swap` 服务（`dinit.services`），另有 `luks`、`lvm` 服务；swap 走 `fileSystems`/`swapDevices` + `dinit.tasks` 处理随机加密 swap |

差异不大，framework 的 zram 时序依赖具体服务名，没有 early-* target 约束。

## 七、tmpfiles

| dinit-chimera | framework |
| --- | --- |
| 使用 `sd-tmpfiles`（sd-tools）；`early-tmpfiles`、`early-tmpfiles-dev` 在 early 阶段执行，`local.target` 依赖 `early-tmpfiles` | 使用 `systemd-tmpfiles`（与 KaOS 相同选择，`services.nix:275`），作为 `tmpfiles` 任务/服务在 stage 2 执行 |

差异：实现来源不同；Chimera 在 early 阶段就执行 tmpfiles，framework 在 stage 2 服务启动时执行。

## 八、用户服务与 turnstile

| 维度 | dinit-chimera | framework |
| --- | --- | --- |
| 用户实例 | 依赖外部 `turnstile` 包 | 内建 `turnstiled` 服务 + PAM 集成（`modules/dinit/user.nix`，注释写明 "mirrors Chimera"） |
| 用户服务目录 | `~/.config/dinit.d`、`/etc/dinit.d/user`、`/usr/lib/dinit.d/user` | `~/.config/dinit.d`、`/etc/dinit/user`（`user.nix`） |
| linger | turnstile 的 `/var/lib/turnstiled/linger/<user>` | `user.nix` 有 linger 处理（460 行附近），机制需要实际验证 |
| session 服务 | turnstile 管理 `XDG_RUNTIME_DIR`、D-Bus 地址 | turnstile 管理，另有 `dinit-umbriel-session` 等本地 session 服务 |

## 九、日志与调试

| dinit-chimera | framework |
| --- | --- |
| 15 个 `dinit_*` kernel cmdline（`dinit_quiet`、`dinit_log_file`、`dinit_log_level`、`dinit_console_level`、`dinit_early_debug` 等） | 支持 `dinit_quiet`、`dinit_log_level`、`dinit_console_level`、`dinit_log_file`、`dinit_auto_recovery`（stage 2 脚本解析）；另有 `dinit-health` 服务、`boottime` 计时工具（`/run/boot` 标记） |

差异：framework 的参数集合比 Chimera 少，但都能从内核 cmdline 临时改；Chimera 多了 early 阶段的参数。

## 十、shutdown

| dinit-chimera | framework |
| --- | --- |
| `services/shutdown-hook` 目录 | `switch-to-configuration.sh` + `/etc/dinit/shutdown-hook`（含 plymouth、`umount -a -r`、VT guard 等定制逻辑） |

framework 的 shutdown 定制更多（关机 splash、umount），Chimera 更通用。

## 十一、recovery / single

| dinit-chimera | framework |
| --- | --- |
| 有 `services/recovery`、`services/single`（救援/单用户） | 有 `single`/`recovery` 服务（`enable = false`，手动 `dinitctl start`），另有 `smooth-recovery` 属性（服务重启策略） |

## 十二、差异清单（framework 相对 Chimera 缺的）

1. **targets 锚点**：已实现 `early-*`、`login-target`、`network.target`、`time-sync.target`；比 Chimera 少的早期阶段细分见第 3 条。
2. **`device@` 设备依赖**：没有按设备依赖的机制。
3. **early 阶段细化**：`early-*` 链已实现；early-tmpfiles、early-net-lo、early-machine-id、early-cgroups 等仍没有独立服务。
4. **`dinit_*` 内核 cmdline 调试参数**：已实现 5 个（见第九节）。
5. **recovery / single 入口**：已实现（`enable = false`，手动 `dinitctl start`）。
6. **LUKS/LVM/ZFS 的 initrd 支持**：framework 的 initrd 只覆盖简单文件系统，复杂根需要额外的 stage-1 脚本。

## 建议（实际实现状态）

1. ✅ **`network.target` / `time-sync.target`**：已实现（`services.nix`），`NetworkManager` 改为依赖 `network.target`。
2. ✅ **`dinit_*` 内核参数**：已实现，stage 2 启动脚本支持 `dinit_quiet`、`dinit_log_level`、`dinit_console_level`、`dinit_log_file`、`dinit_auto_recovery`。
3. ✅ **`device@` 设备依赖（简化版）**：已实现 `dinit.deviceWaits.<name>`，生成 `device-wait-<name>` 服务；完整 udev 动态 `device@` 需要 dinit 的 libdinitctl/devmon，未实现。
4. ✅ **recovery/single 入口**：已实现 `single`/`recovery` 服务（`enable = false`，手动 `dinitctl start`）。
5. ✅ **early 阶段细化**：已实现 `early-prepare.target` → `early-modules.target` → `early-fs-pre.target` → `early-fs-local.target` → `early-devices.target` → `early-console.target` 链。
6. ❌ **LUKS/LVM/ZFS 的 initrd 支持**：未做（按需求跳过）。
