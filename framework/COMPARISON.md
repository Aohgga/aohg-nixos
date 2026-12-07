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
- 本系统：`legion-dinit/hosts/legion/`、`modules/dinit/*`

---

## 1. 配置模块对照（你自己的配置）

| 你的模块 | 本系统 | 说明 |
|---|---|---|
| `system/aohg/primary-user.nix` | ✅ | `aohg` uid 1000、wheel/audio/video/input/render/seat/networkmanager |
| `system/boot/boot.nix` | ✅ | 内核模块、microcode、内核参数、sysctl（split_lock / max_map_count / swappiness）已对齐 |
| `system/core/environment.nix` | 🟡 | PATH、必要环境变量；不是完整 NixOS environment |
| `system/core/hjem.nix` | ✅ | 直接运行 Legion generation 的 `hjem-activate` |
| `system/core/nix.nix` | 🟡 | trusted-users、flakes、caches；GC 用 cron，不是 systemd timer |
| `system/core/overlays.nix` | ✅ | 直接 `pkgs.extend (import .../pkgs)` |
| `system/core/user.nix` | ✅ | fish、密码、gnome-keyring PAM |
| `system/locale/i18n.nix` | ✅ | `zh_CN.UTF-8` |
| `system/network/networking.nix` | ✅ | NetworkManager、nftables、openresolv（替代 systemd-resolved） |
| `system/network/proxy.nix` | ✅ | mihomo + `http_proxy`/`https_proxy`/`all_proxy`/`no_proxy` |
| `system/persistence/aohg.nix` | 🟡 | stage-2 bind 持久化；不是完整 impermanence |
| `system/persistence/impermanence.nix` | 🟡 | 同上 |
| `system/persistence/btrfs-wipe.nix` | ❌ | Legion 不用 btrfs |
| `system/security/agenix.nix` | ✅ | 原生 dinit agenix（pre-activation + agenix 服务） |
| `system/security/security.nix` | 🟡 | sudo/polkit；没有完整 NixOS security 选项 |
| `system/services/dsh.nix` | ✅ | `dsh-web` dinit 服务 |
| `system/services/hardware-tuning.nix` | 🟡 | scx_bpfland、PPD、upower、smartd；steam-hardware 未接 |
| `system/storage/fstrim.nix` | 🟡 | cronie 每周 fstrim，不是 systemd timer |
| `system/storage/journald.nix` | 🟡 | 每个服务写 `/var/log/dinit/*.log`（/var/log 持久化 + logrotate 轮转）；没有 journald 本身 |
| `system/tools/nrs.nix` | ✅ | `nrs build`/`boot`/`switch`/`list`/`rollback`；每代独立 `/boot/dinit/gen-N` + 启动项，loader 默认切换，保留 5 代 |
| `system/tools/update-notify.nix` | ❌ | 未接 |
| `desktop/display/display-manager.nix` | ✅ | greetd + noctalia-greeter |
| `desktop/display/umbriel.nix` | ✅ | umbriel + noctalia，dinit 用户服务 |
| `desktop/input/input-method.nix` | ✅ | fcitx5 + rime |
| `desktop/theme/fonts.nix` | ✅ | 直接 import 你的 Legion fonts 模块 |
| `desktop/theme/theme.nix` | 🟡 | GTK/图标/光标已接；qtengine 未完整 |
| `apps/AudioVideo/*` | ✅ | mpv（含脚本）、musicfox、gpu-screen-recorder、slurp |
| `apps/Development/*` | ✅ | gcc、git、neovim、nil、nixd、zed、jq、wev、android-tools |
| `apps/Education/ttyper.nix` | ✅ | |
| `apps/Game/prismlauncher.nix` | ✅ | |
| `apps/Graphics/swayimg.nix` | ✅ | |
| `apps/Network/*` | ✅ | glide/zen/qbittorrent/wget/yt-dlp/localsend |
| `apps/Office/*` | ✅ | bookokrat、glow |
| `apps/Settings/appimage-manager.nix` | ✅ | store wrapper |
| `apps/System/*` | ✅ | bluetui/btop/fastfetch/fetch/kitty/luciole/nvtop/resources/yazi/vm-curator |
| `apps/Utility/tree.nix` | ✅ | |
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
| `home/default.nix` | ✅ | 通过 hjem manifest |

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
| recovery/single | `single`/`recovery` | `recovery`/`single` | `single`/`recovery` | ❌ |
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
- `recovery`/`single` target：dinit 有 rescue 参数，但没有完整 target。
- `update-notify`（nrs 已就绪，但通知脚本未接）。
- 完整 impermanence（目前是 bind 子集）。
- qtengine 完整配置（现在只有 darkly 包/环境）。
- noctalia 5.6.0 的 theme source bug：社区/内置/壁纸模式映射错误，属于上游问题。
- hjem 家目录配置仍由 aohg-nixos 构建：dinit 侧在运行时从最新 NixOS generation 解析 `hjem-activate@.service`（`nrs hjem` 可查），改 home 仍需重建 aohg-nixos。
- keyring 的 ssh 组件未启动（没有 `SSH_AUTH_SOCK`，ssh 密钥不自动加载）。
- `autoSubUidGidRange` 未开启（`/etc/subuid`、`/etc/subgid` 为空，影响 rootless 容器）。
- Steam Millennium 未接；qtengine 只有包/环境变量，配置不完整。
- `nrs switch` 是尽力而为的热切换：核心服务（dbus/elogind/polkit/greetd/NetworkManager）不热重启，内核/initrd 需重启，会话服务需重新登录。

## 4. 结论

- **日常使用**：可以替代原 NixOS 系统，已经能长期跑桌面、开发、游戏、服务。
- **完全替代原配置树**：还不能——`~/.config` 等 home 文件仍由 aohg-nixos 的 hjem 构建，删掉那棵树就无法再更新 home 配置。把 home 模块迁入 dinit 仓库是"完全替代"的最后一道门槛。
