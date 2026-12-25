# aohg-nixos / Artix / Chimera / KaOS 对照

状态标记：

- ✅ 已用原生 dinit 实现，或直接来自你的配置
- 🟡 有等价实现，但语义/覆盖范围不完全一致
- ❌ 还没有

对照对象：

- 你的配置：`/home/aohg/.config/aohg-nixos`（`hosts/Legion`）
- Artix dinit：`refs` 中的 Artix/KaOS 服务布局 + Artix wiki
- Chimera：`refs/dinit-chimera/services`
- KaOS：`refs/kaos-core/dinit-services`
- 本系统：`hosts/<Host>/`、`system/framework/modules/dinit/*`

`refs/` 是编写对照时使用的外部参考资料，不在本仓库中提交。

---

## 1. 配置模块对照（你自己的配置）

| 你的模块 | 本系统 | 说明 |
|---|---|---|
| `system/aohg/primary-user.nix` | ✅ | `aohg` uid 1000、wheel/audio/video/input/render/seat/networkmanager |
| `system/boot/boot.nix` | ✅ | 内核模块、microcode、内核参数、sysctl（split_lock / max_map_count / swappiness）已对齐 |
| `system/core/environment.nix` | 🟡 | PATH、必要环境变量；不是完整 NixOS environment |
| `local/home.nix` | ✅ | `aohg.home` 在 dinit 任务里把 home 文件链接到 store |
| `system/core/nix.nix` | 🟡 | trusted-users、flakes、caches；GC 用 cron，不是 systemd timer |
| `system/core/overlays.nix` | ✅ | 直接 `pkgs.extend (import .../pkgs)` |
| `system/core/user.nix` | ✅ | fish、密码、gnome-keyring PAM |
| `system/locale/i18n.nix` | ✅ | `zh_CN.UTF-8` |
| `system/network/networking.nix` | ✅ | NetworkManager、nftables、openresolv（替代 systemd-resolved） |
| `system/network/proxy.nix` | ✅ | mihomo + `http_proxy`/`https_proxy`/`all_proxy`/`no_proxy` |
| `system/persistence/aohg.nix` | 🟡 | stage-2 持久化（目录 bind，单文件 bind/symlink）；不是完整 impermanence |
| `system/persistence/impermanence.nix` | 🟡 | 同上 |
| `system/persistence/btrfs-wipe.nix` | ✅ | Mech 和 TB321FU 在 initrd 挂载 root 前执行 wipe；Legion 不用 btrfs |
| `system/security/agenix.nix` | ✅ | 原生 dinit agenix（pre-activation + agenix 服务） |
| `system/security/security.nix` | 🟡 | sudo/polkit；没有完整 NixOS security 选项 |
| `system/services/dsh.nix` | ✅ | `dsh-web` dinit 服务 |
| `system/services/hardware-tuning.nix` | 🟡 | scx_bpfland、PPD、upower、smartd；steam-hardware 规则由 `modules/hardware/steam-hardware.nix` 提供 |
| `system/storage/fstrim.nix` | 🟡 | cronie 每周 fstrim，不是 systemd timer |
| `system/storage/journald.nix` | 🟡 | 每个服务写 `/var/log/dinit/*.log`（/var/log 持久化 + logrotate 轮转）；没有 journald 本身 |
| `system/tools/nrs.nix` | ✅ | `nrs build`/`boot`/`switch`/`list`/`rollback`；每代独立 `/boot/dinit/gen-N` + 启动项，generation 继承 NixOS system profile，按安装顺序保留最近 5 代；`boot` + 重启是原子边界，`switch` 是非原子热切换 |
| `system/tools/update-notify.nix` | ✅ | 已接（`modules/system/update-notify.nix`，默认由 cron 每周检查） |
| `desktop/display/display-manager.nix` | ✅ | greetd + noctalia-greeter |
| `desktop/display/umbriel.nix` | ✅ | umbriel + noctalia，dinit 用户服务 |
| `desktop/input/default.nix` | ✅ | fcitx5 + rime |
| `desktop/theme/fonts.nix` | ✅ | 直接 import 你的 Legion fonts 模块 |
| `desktop/theme/theme.nix` | ✅ | GTK/图标/光标和 qtengine 主题已接，按主机差异配置 |
| `apps/Audio/*` | ✅ | musicfox、wiremix |
| `apps/Video/*` | ✅ | mpv（含脚本）、gpu-screen-recorder、bilibili-tui |
| `apps/Development/*` | ✅ | gcc、git、neovim、nil、nixd、zed、jq、android-tools |
| `apps/Education/ttyper.nix` | ✅ | |
| `apps/Game/prismlauncher.nix` | ✅ | |
| `apps/Graphics/swayimg.nix` | ✅ | |
| `apps/Network/*` | ✅ | mihomo/qbittorrent/wget/yt-dlp/localsend |
| `apps/Office/*` | ✅ | bookokrat、glow |
| `apps/System/*` | ✅ | bluetui/btop/flatpak/luciole/nvtop/resources/virtualbox/vm-curator |
| `apps/Terminal/*` | ✅ | elyterminal/fish/kitty/yazi |
| `apps/Utility/*` | ✅ | fastfetch/fetch/tree/wev/wl-kbptr |
| `apps/Utility/app2unit.nix` | ❌ | 故意不装，systemd 专用 |
| `hosts/Legion/.../jellyfin.nix` | ✅ | jellyfin 包 + dinit 服务 |
| `hosts/Legion/.../glide-browser.nix` | ✅ | 从你的 overlay |
| `hosts/Legion/.../zen-browser.nix` | ✅ | 从你的 overlay |
| `hosts/Legion/.../mouselook.nix` | ✅ | 包 + `mouselook` 用户服务 |
| `hosts/Legion/.../cursors.nix` | ✅ | miku-cursors + Bibata |
| `hosts/Legion/.../fonts.nix` | ✅ | 直接 import |
| `hosts/Legion/.../greeter.nix` | ✅ | noctalia-greeter + cursor/output |
| `hosts/Legion/.../swayimg.nix` | ✅ | |
| `hosts/Legion/.../audio.nix` | 🟡 | pipewire/alsa；没有完整 hardware audio 选项 |
| `hosts/Legion/.../bluetooth.nix` | ✅ | bluez dinit 服务 |
| `hosts/Legion/.../graphics.nix` | ✅ | NVIDIA legacy_580 + Intel |
| `hosts/Legion/.../system/boot.nix` | 🟡 | 内核模块；部分参数 |
| `hosts/Legion/.../filesystem.nix` | ✅ | tmpfs `/`、`/home`、xfs `/persistent`、vfat `/boot`、`/data` |
| `hosts/Legion/.../xdg-dirs.nix` | 🟡 | 没有 xdg-user-dirs 生成 |
| `apps/Game/steam.nix` | 🟡 | steam + protontricks + protonplus + steam-hardware udev 规则；millennium overlay 未接 |
| `local/home.nix` | ✅ | `aohg.home` 部署 home 文件 |

---

## 2. 服务对照

### 2.1 核心/早期启动

| 功能 | Artix dinit | Chimera | KaOS | 本系统 |
|---|---|---|---|---|
| boot | `boot` | `boot` → `system` | `boot` | ✅ `boot` |
| system target | `system`/`rcboot` | `system` | `rcboot` | 🟡 `boot` 直接 waits-for.d |
| local target | `local` | `local.target` | `filesystems` | 🟡 `local-fs` |
| login target | `login` | `login.target` | `loginready` | ✅ `turnstiled`/`greetd` |
| network target | `network` | `network.target` | `network.target` | 🟡 NetworkManager |
| early filesystems | `early-filesystems` | `early-*` | `early-filesystems` | ✅ stage-1 |
| filesystems | `filesystems` | `early-fs-local.target` | `filesystems` | ✅ `local-fs` |
| rootfs check | `rootfscheck` | `early-root-fsck` | `rootfscheck` | 🟡 stage-1 |
| cgroups | `cgroups`/`cgroup-setup` | `early-cgroups` | `cgroups` | ✅ stage-2 cgroup2 |
| modules | `modules` | `early-modules` | `modules-load` | ✅ `modprobe` |
| hostname | `hostname` | `early-hostname` | `hostname` | ✅ `hostname` |
| hwclock | `hwclock` | `early-hwclock` | `hwclock` | ✅ `hwclock` |
| NTP | `openntpd`/`chrony` | `chronyd` | `chronyd` | ✅ `chronyd`（rtcsync，握手后写 RTC） |
| tmpfiles | `tmpfiles` | `early-tmpfiles` | `tmpfiles` | ✅ `tmpfiles` |
| sysctl | `sysctl` | `early-sysctl` | — | ✅ `sysctl` |
| boot splash | plymouth | plymouth | plymouth | ✅ i915 在 initrd 里加载（`boot.initrd.kernelModules`），initrd 脚本先 seed `/run/udev/data/c<maj>:<min>` 让 libudev 认为 DRM 设备已初始化，plymouth 从 stage 1 起就在 i915 上画（不碰 simpledrm），跨 switch_root 存活；cmdline `quiet splash loglevel=3` + 成功路径不写 `/dev/console`（改 `/dev/kmsg`）避免 fbcon deferred takeover 重绘文本；`plymouth-quit` 等 greetd 的前置服务就绪后才执行，`--retain-splash` 留最后一帧，主题的 end animation 让转圈淡出消失；自定义 `legion` 主题与 `.splash` 同图（纯黑 + 220px 雪花）|
| swap/zram | `swap` | `early-swap`/`zram-device` | `swap` | ✅ `zram` |
| recovery/single | `single`/`recovery` | `recovery`/`single` | `single`/`recovery` | 🟡 服务入口存在，默认关闭 |
| welcome | `welcome` | — | `welcome` | 🟡 `/etc/issue` |
| syslog | `syslog-ng` | `metalog` | `syslogd` | ✅ `syslogd`（sysklogd 2.8，内核日志内置，logrotate） |

### 2.2 设备/总线/会话

| 功能 | Artix | Chimera | KaOS | 本系统 |
|---|---|---|---|---|
| udev | `udevd`/trigger/settle | `early-devd`/`early-dev-*` | `udevd`/trigger/settle | ✅ |
| mdevd | 可选 | 可选 | — | ✅ `mdevd` |
| dbus | `dbus` | `dbus` | `dbusd` | ✅ `dbusd` |
| elogind/logind | `elogind` | turnstile | `logind` | ✅ `elogind` |
| seatd | 可选 | — | `seatd` | ❌ 关闭（用 elogind） |
| turnstile | `turnstile` | `turnstiled` | `turnstiled` | ✅ |
| polkit | `polkitd` | `polkitd` | `polkitd` | ✅ `polkitd`（PAM 把用户管理器 graft 进会话 cgroup，polkit agent 可用） |
| accounts-daemon | ✅ | ✅ | ✅ | ✅ |

### 2.3 登录/桌面

| 功能 | Artix | Chimera | KaOS | 本系统 |
|---|---|---|---|---|
| getty | `agetty` | `getty` | `tty1..6` | ✅ `getty-tty2..tty7`（6 个文本控制台） |
| greetd | greetd-dinit | — | greetd | ✅ `greetd` |
| greeter | 任意 | — | noctalia/niri | ✅ `noctalia-greeter` |
| user dinit | turnstile | turnstiled | turnstiled | ✅ turnstile |
| 用户 dbus | 用户服务 | 用户服务 | 用户服务 | ✅ `dbus`/`dbus-setenv` |
| pipewire | 用户服务 | 用户服务 | 用户服务 | ✅ |
| fcitx5 | 用户服务 | 用户服务 | 用户服务 | ✅ `fcitx5` |
| mouselook | — | — | — | ✅ 用户服务 |
| ydotool | — | — | — | ✅ `ydotoold` |
| wl-kbptr | — | — | — | ✅ 打过 label-tweaks 补丁 |
| XDG portal | 用户/系统 | 用户 | 用户 | ✅ xdg.portal + luciole |
| 声音主题 | `sound-theme-freedesktop` 可选 | 可选 | 可选 | ✅ `xdg.sounds` |
| noctalia | — | — | — | ✅ 用户服务 |

### 2.4 网络/存储/工具

| 功能 | Artix | Chimera | KaOS | 本系统 |
|---|---|---|---|---|
| NetworkManager | ✅ | 可选 | ✅ | ✅ |
| mihomo | 可选 | 可选 | 可选 | ✅ |
| nftables | ✅ | ✅ | ✅ | ✅（默认规则） |
| sshd | ✅ | ✅ | ✅ | ✅ |
| cron | `cronie` | `cronie` | `cronie` | ✅ `crond` |
| fstrim | timer/cron | cron | timer | ✅ cron 每周 |
| smartd | ✅ | 可选 | ✅ | ✅ |
| PPD/upower | ✅ | 可选 | ✅ | ✅ |
| scx | 可选 | — | — | ✅ `scx_bpfland` |
| nix-daemon | — | — | — | ✅ |
| dsh-web | — | — | — | ✅ |

---

## 3. 仍缺的

- journald 语义：已有 `syslogd` + 每服务文件日志，但没有 `journalctl`（结构化/按 unit 过滤/coredump）。
- `recovery`/`single` target：有 rescue 参数和手动服务入口，但没有完整 target。
- 完整 impermanence（目前是目录 bind、单文件 bind/symlink 子集）。
- home 文件由 dinit 树自己的 `aohg.home`（`local/home.nix`）部署，不依赖 hjem。
- keyring 的 ssh 组件已通过 gnome-keyring PAM 和 `SSH_AUTH_SOCK` 启动。
- `autoSubIdRange` 已开启（`local/user.nix`），`/etc/subuid`、`/etc/subgid` 会生成。
- Steam Millennium 未接；qtengine 已提供带官方选项的 dinit 模块，主题配置在主机/共享配置中，仍需随上游版本复核。
- `nrs switch` 是尽力而为的热切换：核心服务（dbus/elogind/polkit/greetd/NetworkManager）不热重启，内核/initrd 需重启，会话服务需重新登录；loader 默认项只在 activation 和健康检查通过后提交，失败时仍指向旧代。完整原子性用 `nrs boot` + 重启，详见 [atomic-updates.md](../../docs/atomic-updates.md)。

## 4. 结论

- **日常使用**：可以替代原 NixOS 系统，已经能长期跑桌面、开发、游戏、服务。
- **完全替代原配置树**：可以——home 文件已由本树的 `aohg.home` 部署，当前仓库只保留 dinit 实现。
