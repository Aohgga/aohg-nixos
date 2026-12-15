# 状态

> 两套配置都可以日用：当前 **Mech 运行这套 dinit 版**（第 59 代）；仓库根目录
> `systemd/` 下是另一套完整实现，保留作回退。
>
> 原子更新边界见 [docs/atomic-updates.md](docs/atomic-updates.md)：完整原子更新用
> `nrs boot` + 重启；`nrs switch` 是非原子热切换。

最后更新：2026-12-15。本文件只写"现在是什么状态"和"踩过的坑"。

## 2026-12-12 更新（这个文件之前的日期是 12-08，下面是新增状态）

- **Mech 已在 dinit 上日常使用**（Gen 30+，通过 `nrs switch` 安装）。
- 本轮修复的关键问题：
  - **FD 限制**：turnstiled/greetd 增加 `rlimit-nofile = 524288`；`/etc/security/limits.d/99-pbz-nofile.conf` 设置 soft/hard 524288。Proton/wineserver 不再在 logo 阶段崩溃。
  - **umbriel**：dinit 的 umbriel 对齐到 systemd 树同一个 commit（`e79cecd`，1.0.0），换回 `.tack` pin 构建；服务改成 triggered（1.0.0 的 dinit 架构）。
  - **sysctl**：补齐 systemd `50-default.conf` 默认（`fs.protected_*`、`kernel.sysrq=16`、`core_uses_pid`、`fq_codel`、`rp_filter`）。
  - **nvidia early 加载**：`boot.kernelModules` 恢复 nvidia 系列（与 systemd 一致），避免游戏 Vulkan 卡在未就绪的 GPU 上。
  - **vboxnet0**：udev 的 MAC 重命名把接口改成 `enx0a0027000000`，用 `.link` + `services.udev.packages` 钉回名字。
  - **/var/tmp**：tmpfiles 补建（flatpak revokefs 需要）。
  - **tmpfiles 时序**：`home-activate` 保持不依赖 tmpfiles（加了 `before` 会成环），`unsafe path transition` 警告已确认无害。
  - **splash/plymouth**：UKI splash 图片修了 convert 的 `-resize` 错误（之前把黑画布也缩成 220x124，雪花上下被裁）；Mech 用 2560x1440 全屏图 + initrd plymouth。
  - **WLR_DRM_DEVICES**：Mech 用 PCI by-path 固定 i915 为合成器主 GPU。
  - **日志持久化**：/var/log bind 到 /persistent。
  - **Steam/protontricks**：从共享 apps 移到 Legion 专属。
  - **agenix**：过滤 age 的 pq-warning。
  - **accounts-daemon**：过滤 homed/tcb 警告。
- 已知剩余差异：
  - turnstile 的 `sanitize rlimits` 让 `dinit --user` 的 soft nofile=1024（hard 524288，设计行为）；游戏链走 greetd/umbriel，不受影响。
  - dinit 无 systemd cgroup 委托；部分 systemd 服务（coredump、nvidia-persistenced）缺失。
  - `tests -A dinit` 通过，`dinit-udev`/`dinit-desktop`/`dinit-user` 未跑过。


## 一句话

仓库现在有两套都可以日用的完整配置：**Mech 日常运行 dinit 版**（nrs 第 59 代，
`/proc/1/comm` = `dinit`），`systemd/` 版保留作回退和对照。dinit 版已补全 nrs、
修了关机 splash；原子更新使用 `nrs boot` + 重启，`nrs switch` 只做非原子热切换。
gen59 已完整构建并启动；QEMU 集成测试仍未跑。

## 构建状态（2026-12-08 本轮）

```
legion toplevel  hxnbmf53…   (含应用归属对齐)
legion-console   xmax4s3c…
mech             virtualboxExtpack 打包问题已修，求值/override 通过；
                 完整构建（VirtualBox 源码编译）本轮没跑完
mech-console     同上
```

`nrs` 已用新版本验证：`nrs version/help/doctor/check/diff` 均正常（doctor 报
`/boot` 剩余 351MB）。`environment.systemPackages` 仍在 160+；`~/.config/noctalia/config.toml`
正常生成。

## 本轮改动

### nrs 补全（`config/system/tools/nrs.nix`）

- 恢复 systemd 版 nrs 的功能面，按 dinit 重写：
  `build / boot / switch / list / rollback / generations / diff / check /
  verify / update / bump / gc / doctor / version / help`。
- 子命令单一来源（`ops` 列表）生成 usage、fish 补全和 bash 补全；fish 补全装进
  `share/fish/vendor_completions.d/nrs.fish`，bash 补全装进
  `share/bash-completion/completions/nrs`（这个框架没有 `programs.bash` 模块，
  不能再用 `programs.bash.interactiveShellInit`）。
- 默认操作改回 `switch`（与 systemd 版 `nrs` 一致）；`switch` 安装启动项时沿用当前
- classic 条目的 `options` 直接取构建产物 `result/loader/entries/dinit.conf` 的那一行，
  因此带上 `boot.kernelParams`（以前是硬编码 `loglevel=4`，会丢 `nvidia-drm.modeset=1`）。
- `list` 显示条目类型、当前系统标记；`doctor` 检查 /boot 空间、持久化根、secrets、
  PID 1、dinit-health、代理。
- 新增 `scripts/update-pkgs.nix`（`nrs bump/update` 的 nix-update 入口）和
  `scripts/verify.sh`（装机后自检，`nrs verify` 调用）。

### 关机 Plymouth 文字（`framework/modules/dinit/{services,default}.nix`）

根因有两个，叠在一起就是关机时先看到约 5 秒控制台文字、最后才闪一下 splash：

1. **`plymouth-shutdown` 原来在 `boot.d` 里。** 它随 boot 一起最早启动，按 dinit
   “反向停止”的规则就最后才停，于是整个 rollback 屏幕都没人管。
   现在 `enable = false`（不进 boot.d），改成 **greetd 的硬依赖**
   （`depends-on: plymouth-shutdown`）：greetd 停 → 它立刻停，stop-command 在
   rollback 开头就接管屏幕。
2. **原 stop-command 用 `loginctl terminate-seat seat0` 同步等会话退出。** 实测要
   约 5 秒；这期间合成器收到 SIGTERM 优雅退出，wlroots 把 VT 从 KD_GRAPHICS 切回
   KD_TEXT，fbcon 就把控制台缓冲（greeter/会话在图形模式下写的日志）重绘出来。
   现在改成：`dmesg -n 1` → 对每个 `/dev/dri/card*` 用 `fuser -k -9` 直接 SIGKILL
   持有 DRM 的进程（VT 留在 KD_GRAPHICS，最后一帧冻结）→ 等 DRM 释放 → 清空
   VT 缓冲 → 启动 `plymouthd --mode=shutdown`（最多重试 3 次）→ 再把
   `loginctl terminate-seat` 放后台收尾。
3. dinit 的 shutdown helper 会先 `kill(-1, SIGTERM/SIGKILL)` **再**跑
   `/etc/dinit/shutdown-hook`，所以 rollback 开头的 splash 会被它杀掉；hook 里重新
   拉起 splash（也加了 `dmesg -n 1` 和清 VT），一直覆盖到 poweroff/reboot。
4. `nrs switch` 的热切换**绝不能停 `plymouth-shutdown`**（它的 stop-command 会杀当前
   会话），已把它加进 `restart_changed` 的 protected 列表。

### 第二轮：运行时审计修复（2026-12-08）

- **scx 调度器缺 debugfs**：日志里 `scx_lavd` 报 `No debugfs mount found` 后
  退出（exit 101），`/sys/kernel/sched_ext/root/ops` 为空，sched_ext 实际没
  生效。stage 2 现在挂载 `/sys/kernel/debug`（像 systemd 一样）。
- **sshd 根本没启动**：openssh 模块只有 `dinit.legacy.services.sshd`（inert），
  `services.openssh.enable = true` 形同虚设。改成真正的 `dinit.services.sshd`
  （`-D -e`、`waits-for ssh-keygen/syslogd`）；`/var/lib/sshd` 加进两台机器的
  持久化，主机密钥不再每次启动都换。
- **cron 每分钟报错**：cronie 的 spool 是 `/var/spool/cron`，仓库却创建了
  `/var/spool/cron/crontabs`，于是 `OPENDIR/STAT FAILED (/etc/cron.d)` +
  `(crontabs) ORPHAN (no passwd entry)` 每分钟刷屏。改为创建 `/var/spool/cron`
  和 `/etc/cron.d`，并用 `r` 清掉旧 `crontabs` 目录。
- **noctalia-greeter 写不了 sync.toml**：impermanence 的 bind 目标规则排在
  users 模块后面，把 `/var/lib/noctalia-greeter` 改回 `root:root`，greeter 的
  原子写失败（`failed to save sync.toml`）。在 tmpfiles 最后加 `z` 规则把属主
  改回 `greeter`。
- **Mech virtualbox 扩展包**：`pkgs.virtualboxExtpack` 是单个文件，直接放进
  `environment.systemPackages` 会让 `buildEnv` 失败。改成
  `cfg.package.override { extensionPack = ...; }`（与上游 NixOS 一致）。
- **nrs 不再堆重复 generation**：toplevel 和启动文件都没变、且请求的条目类型
  已存在时，只把 loader 默认项指回去；以前重复 `nrs` 每次都复制 85MB 并新增
  一个 generation。
- **nft CLI** 加进系统包（nftables 服务早就在用，但命令行没有 nft）。
- `scripts/verify.sh` 增加 sshd/debugfs/cron/greeter 属主检查。

### 第六轮：应用归属对齐 pre-dinit（2026-12-08）

对照 dinit 迁移前的 5883723，恢复“主机专属应用”的边界：

| 应用 | 迁移前 | 本轮后 |
|---|---|---|
| Jellyfin 服务端 | Legion | Legion（`hosts/Legion/config/apps/jellyfin.nix`） |
| glide-browser | Legion | Legion |
| zen-browser | Legion | Legion |
| mouselook（含用户服务） | Legion | Legion（服务移到 `hosts/Legion/config/desktop/mouselook.nix`，健康检查改为按需） |
| jellyfin-mpv-shim | Mech | Mech |
| splayer-next | Mech | Mech |
| helium | Mech | Mech |
| reims-ctl | Mech | Mech（`hosts/Mech/config/apps/reims-ctl.nix`） |
| lact | Mech | Mech（框架 `services.lact`，无独立 app 文件） |
| mpv/musicfox/…、virtualbox | 共享 | 共享 |

- 迁移前这些 host 专属的应用文件还各自声明了持久化（glide 的
  `.config/glide` + `.mozilla/glide`、zen 的 `.config/zen`）；持久化由各自的
  应用模块登记（`glide-browser.nix` 已经包含 `.mozilla/glide`），host 的
  `config/system/persistence.nix` 只放主机级系统路径和 home 根。
- Mech 不再安装 Jellyfin 服务端（只剩 `jellyfin-mpv-shim` 客户端）。
  nftables 的 `tcp/8096` 也改成按 `config.dinit.services ? jellyfin` 生成：
  Legion 有该服务所以放行，Mech 不再放行（22/53317 等共享规则不变）。
- 2018 款 Y7000 没有 ACPI `platform_profile`（`lenovo-wmi-gamezone` probe
  失败是固件限制，LenovoLegionLinux 也从 2020 款起支持），保持
  power-profiles-daemon 只控 CPU governor/EPP 的现状，不再尝试。

### 第五轮：清理与关机 unmount（2026-12-08）

- 两台机器都删掉 `vim`（保留 `neovim`，`EDITOR` 本来就是 nvim）；顺带
  `gvim.desktop` 的 verify 警告也消失。
- Mech 专属应用从共享 bundle 移到 `hosts/Mech/config/apps/`：
  `helium`、`splayer-next`、`jellyfin-mpv-shim`；`lact` 由框架的
  `services.lact` 提供（不再单独放 app 文件）。Legion 上这四个包都不再安装，
  Legion 的 helium fontconfig 规则也删了。Jellyfin **服务端**仍两台都有。
- 关机 unmount：stage2 现在创建 `/bin/umount`（util-linux）和
  `/sbin/swapoff`；shutdown hook 返回 1，dinit 的 helper 会接着执行
  `swapoff -a` + `umount -a -r`，输出被 splash 的 KD_GRAPHICS 挡住。
  注意 `/nix`（以及作为其来源的 `/persistent`）不能真正 umount——helper 和
  plymouthd 都在 `/nix/store` 里运行；`umount -r` 会尽量把 `/nix` 和
  `/persistent` remount 成只读，`/boot`、`/data`、home/var 的 bind 会被卸载。
  要做“连 /nix 都卸载”的完整方案，得把 plymouthd+库+主题拷到 tmpfs 再运行，
  代价较大，暂不做。
- `platform_profile`：Y7000（81FW，2019）上 `lenovo-wmi-gamezone` probe 失败；
  `ideapad-laptop` 目前被 blacklist。先按下面的命令试 `ideapad-laptop`，
  能出 `platform_profile_choices` 再改配置。

### 第四轮：关机文字的真正来源（2026-12-08）

前几轮一直以为文字是 fbcon 重绘合成器/会话的缓冲，但查下来不是：

- 正常运行时 `vtcon` 只有 dummy console，fbcon 一直处于
  `Deferring console take-over`，**从未绑定**；所以文字不是 VT 控制台画的。
- 真正的时间线在 dinit 的 shutdown helper（`shutdown.cc`）里：
  `kill(-1, SIGTERM)` → 等 1 秒 → `kill(-1, SIGKILL)` → 跑 hook。
  `plymouthd` 实现了 SIGTERM 处理（`received SIGTERM`、`deactivate_console`），
  被 SIGTERM 后会**把 VT 切回 KD_TEXT** 并退出；随后 helper 写
  `/dev/console` 的 "Executing shutdown hook..."（以及之前写入缓冲的
  "Sending TERM/KILL..."）在 KD_TEXT 下触发 fbcon takeover，文字就这样闪出来。
- 修复：新增 `dinit-vt-guard`（[services.nix](/home/aohg/.config/aohg-nixos/dinit/framework/modules/dinit/services.nix)），
  在 early splash 之前启动，忽略 SIGTERM，每 20ms 对 `/dev/tty1` 重新
  `KDSETMODE=KD_GRAPHICS`；helper 的 SIGKILL 才把它带走，VT 留在 graphics
  模式，hook 再起新 splash。这样 helper 的 SIGTERM 不会让控制台重新可见。
- 诊断：hook 现在把 vtcon 状态、`/dev/vcs1` 缓冲、`dmesg` 尾部写到
  `/persistent/shutdown-debug.log`。09:50:31 的实际关机确认：vtcon 只有
  dummy（fbcon 未绑定），VT 缓冲里是
  `turnstiled: pam_unix(...): session closed`、
  `nm-dispatcher: Caught signal 15, shutting down...`、
  `Sending TERM/KILL to all processes...`、`Executing shutdown hook...`
  ——guard 生效后这些文字没有再显示，用户确认关机正常。
- 关机提速：hook 原来在 splash 起来后固定 `sleep 2.5`，但 splash 会一直
  留到 poweroff，这 2.5 秒是纯延迟；改成 0.3 秒（already-up 分支 1.5→0.5）。
  实测关机 ~4.8 秒（elogind 到 hook done），改完预计 ~2.6 秒。剩下的 1 秒
  是 dinit shutdown helper 里 `SIGTERM → 等 1 秒 → SIGKILL` 的硬编码，
  要再快需要给 dinit 打补丁，风险和收益不成比例，暂不做。

顺带修了 `mouselook`：它比系统服务 ydotoold 先启动时会
`cannot connect /run/ydotoold/socket: Connection refused`，然后被重启限制
停掉；现在启动脚本先等 socket 再 exec。

日志里其他错误（本轮只记录，未改）：
- NetworkManager 自带 `90-nm-cloud-setup.sh` 在每次联网时调用 `systemctl`
  （不存在）→ dbusd 日志里两行噪音，功能无影响。
- accounts-daemon：`/etc/tcb`、`org.freedesktop.home1` 不存在，属正常警告。
- jellyfin：插件 manifest 拉取失败（网络）；
- dsh-web：DeepSeek model listing 偶尔超时（网络/代理），另外会把带
  `?token=` 的本地 URL 写进日志（仅本机）。
- mihomo：`GeoSite.dat` 缺失的 GEO 更新时间错误（不影响代理），关机时
  `TUN default interface lost` 属正常。
- dinit.log 里的 `umbriel-config-patch`/`remount-nix-store`、scx-loader 里的
  `No debugfs mount found` 都是旧 boot 的历史行；当前 boot 干净，scx 已加载
  `bpfland_1.1.5`。

### 第三轮：scx 仍然没加载（2026-12-08）

debugfs 修好后 `scx_loader` 还是没加载调度器：`/sys/kernel/sched_ext/state`
一直是 `disabled`，日志停在
`Starting scx_loader monitor as standard process without dbus interface`。
根因是 `dbusd` 的 `depends-on` 只保证进程 fork 了、不等 socket；
`scx_loader` 在 `/run/dbus/system_bus_socket` 出现前连 D-Bus 失败，就永久
退化成 monitor 模式，`default_sched` 自然不会加载。
修复（[power/default.nix](hosts/<Host>/config/hardware/power.nix)）：
启动脚本先等 socket，再 exec `scx_loader -a`；另加一次性 `scx-sched` 任务
用 `scxctl restore` 兜底。`scripts/verify.sh` 增加
`/sys/kernel/sched_ext/root/ops` 检查。

## 验证状态

- 通用服务实现集中在 `local/services/`（jellyfin、mouselook、xdg-data-dirs、hwclock）；
  vboxnet0 作为 VirtualBox 的配套服务归 `programs.virtualbox` 管理。模块选项按 NixOS
  官方模块的方式提供外部声明点：
  `enable`、`package`、`user`、目录/端口/参数等（命名空间是 `aohg.services.*`，
  与 nixpkgs 官方的 systemd 模块区分），hosts 与 nixos 只写
  `aohg.services.<name>.enable = true;` 和需要覆盖的值；服务声明全部直接写
  dinit-service(5) 原生键（`run-in-cgroup`、`rlimit-nofile`、`options` 等），不再
  有语义 schema。改动前后 Mech 的
  `system.build.dinitServices` 与 `environment.etc."dinit/user".source`、Legion 的
  `environment.etc."dinit/user".source` 逐字节一致；Legion 的 `dinitServices`
  只有 `legion-xdg-dirs` 改名为 `xdg-data-dirs` 这一处任务名变化。框架 8 个测试
  （`dinit`、`dinit-udev`、`dinit-desktop`、`dinit-user`、`boot`、`dhcpcd`、
  `firewall`、`multi-node`）求值通过。
- cgroup 资源限制试点：`dinit.cgroups` 在 stage 2 建 cgroup v2 树并写
  `memory.max`/`pids.max`；`nix-daemon`、`sshd` 用 `run-in-cgroup` 进独立
  cgroup，sshd 加 `rlimit-core = 0`，nix-daemon 加 `oom-score-adj = -500`。
  `dinit-check` 能解析生成的服务文件；Mech 的 `dinitServices` 只有这两个服务
  多出上述键，其他服务逐字节未变。socket activation 未启用（dinit 的
  `socket-listen` 只是预开 socket、用 LISTEN_FDS 交给服务，不是按需启动，
  需要服务本身支持）；`no-new-privs` 需要重新构建 dinit 开启 capabilities，
  当前不可用。
- cgroup 限制按 systemd 语义扩展：`dinit.cgroups` 支持 MemoryMax/MemoryHigh/
  MemoryLow/MemoryMin/MemorySwapMax/CPUQuota/CPUWeight/TasksMax/IOWeight/
  IOReadBandwidthMax/OOMPolicy 对应的 cgroup v2 文件；nix-daemon（8G/6G/swap 0/
  800%/weight 50/8192 pids/oom.group）、sshd（1G/256 pids）、dsh-web（4G/3G/
  2048 pids/oom.group）试点。stage 2 生成的命令、`dinitServices` 和框架测试
  都已检查。
- 每个有 `command` 的服务现在自动获得 `/system/<name>` cgroup（stage 2 建目录，
  服务文件注入 `run-in-cgroup`，显式设置的保留），等价于 systemd 每个服务一个
  cgroup；资源限制仍按同名路径写在 `dinit.cgroups`。Mech 生成结果：55 个 cgroup
  目录、52 个服务文件带 `run-in-cgroup`（其余是没有进程的 internal 目标/boot）。
- 框架模块只保留本树实际使用的：programs 16 个（coreutils、dconf、fish、
  gnome-keyring、ifupdown-ng、modprobe、pipewire、plymouth、resolvconf、sh、
  shadow、sudo、virtualbox、xinit、xorg、ydotool），services 30 个；xorg/xinit
  由 shadow 模块引用，ifupdown-ng/dhcpcd/nftables 由框架测试使用。
- 用户会话没有独立 cgroup 细分：用户 dinit 在 `/system/turnstiled`（turnstile
  没有 cgroup 委托），资源限制只作用于 `/system/*` 下的系统服务。
- greetd 的重启限制用 dinit 默认（3 次/10 秒）。

- 构建：legion / legion-console 通过（toplevel `3k37x130…`）；mech 的 virtualbox
  扩展包问题已修、override 求值通过，但完整构建（VirtualBox 源码编译）没跑完。
- 已装机验证（当前 `lkwag07…`，本轮第一版）：关机日志里
  `stop-command start → drm wait done (0) → splash up (try 1)` 只隔 0.4s，
  不再是以前约 5 秒的文字窗口；`nrs verify` 的 plymouth 段全部通过。
- 离线/构建期验证：`sshd` 在 boot.d、`waits-for ssh-keygen/syslogd`；
  tmpfiles 的 `z` 规则排在 impermanence 之后；`/var/lib/sshd` 有 fstab bind；
  stage2 含 debugfs 挂载；`nft` 在 systemPath；`nrs` 通过 `bash -n` 与
  `check/diff/doctor/version` 实跑。
- 已装机验证（`3k37x130…`，第二轮）：sshd 监听 22、debugfs 挂载、`/etc/cron.d`
  与 cron spool 正确、greeter 目录属主正确、nft 可用；`nrs verify` 只剩
  sched_ext 一项失败（第三轮才修）和已清理的持久化残留。
- 已装机验证（`8ipxa32i…`，第三轮）：`/sys/kernel/sched_ext/root/ops` =
  `bpfland_1.1.5_…`，`nrs verify` 全部通过（仅 gvim.desktop 与 /boot 权限两条
  warn）；sshd、debugfs、cron、greeter、nft 均通过。
- 已装机验证：第四轮 VT guard（关机不再闪字）；`nrs verify` 全部通过；
  sched_ext = `bpfland_1.1.5`。
- 未验证：第五轮的 splash 内 umount（`sl6q4ynk…`，下次关机看是否正常；
  `/persistent` 应变成只读或保持挂载）、`nrs switch` 热切换、`nrs bump/update`。
- Mech：应用归属调整后求值通过；包列表确认只有
  lact/helium/splayer-next/jellyfin-mpv-shim/reims-ctl/neovim，没有
  jellyfin 服务端、glide/zen、mouselook。完整构建仍未跑完。

## 经验（踩过的坑）

1. **`_module.args` 不装包**：服务用 `mihomoPkg` 这类参数只是拿到绝对路径，
   CLI 不会进 PATH。删"应用条目"前要确认它真的被别的**已安装包**拉进来。
   把 `nvidia-drm.modeset=1` 丢了，NVIDIA 完全不参与（PRIME/硬解全废）。
   classic 条目同理，`options` 要用构建产物那一行，不要手写。
3. **图形会话变量要走 pam_env**：`environment.variables` 只对登录 shell 生效。
4. **dinit 的 `command` 不做 shell 解析**：`;`、重定向、展开要包 `writeShellScript`。
5. **initrd 里的 bind mount 要先建源目录**（tmpfiles 在 stage 2 才跑）。
6. **btrfs-wipe 在 initrd 挂 root 之前**：脚本里多行 `if` 要用子 shell 包起来。
7. **bootloader entry 按 NixOS builder 格式**：`title NixOS (Generation N …, built on D)`、
   `version` 裸数字、`options` 以 `init=` 开头、`machine-id`、`sort-key` 分组；
8. **Nix 参数表里 `...` 必须最后且不带逗号**。
9. **`/boot` 是 `fmask=0077`**：普通用户（含 fish 通配符）读不了目录，命令要放
   `sudo sh -c '...'` 里；`/boot` 只有 1G，每代 85M，`NRS_KEEP=5` 已经比较紧。
10. **依赖判断**：只有"被已安装包拉进来"的才算依赖；服务/模块引用的不算。
11. **dinit 关机顺序 = 启动顺序反过来**：想让某个 stop-command 在 rollback 开头跑，
    就不能让它随 boot 启动；用 `depends-on` 挂在晚启动的服务（greetd）下面。
    `waits-for` 只影响启动，不影响停止顺序。
12. **dinit 的 shutdown helper 会杀掉所有进程再跑 hook**：rollback 里起的 splash
    一定活不到最后，必须在 hook 里重新起。
13. **`hostname(1)` 不在 PATH 里**：这个系统只有 `pkgs.nettools` 的绝对路径；
    脚本里读 `/proc/sys/kernel/hostname`。
14. **框架没有 `programs.bash` 模块**（只有 `modules.programs.bash`，host 没 import）：
    bash 补全只能作为文件装进 `share/bash-completion`。
15. **`nix-update` 的 `-f` 入口要单独写**：根 `default.nix` 返回 attrset，
    `scripts/update-pkgs.nix` 返回只含可更新包的集合。
16. **`services.*.enable = true` 不代表服务真的在跑**：框架曾有一批
    `dinit.legacy.services.*`（inert），sshd 就是漏网之鱼；现在保留的服务模块
    已清掉 legacy，但盘点时仍要把 `/etc/dinit.d` 和启用的服务对一遍。
17. **tmpfiles 的属主会被后来者覆盖**：impermanence 给 bind 目标追加的
    `d … root root` 会盖掉前面的 `d … greeter greeter`；需要属主的目录用
    `lib.mkAfter` + `z` 规则放到最后。
18. **cronie 的 spool 是 `/var/spool/cron`**，不是 `/var/spool/cron/crontabs`；
    后者会被当成一个不存在的用户，每分钟报 ORPHAN。
19. **debugfs 不会自动挂载**：sched_ext（scx_*）依赖 `/sys/kernel/debug`，
    脚本化 stage 2 要自己挂。
20. **`nix config show` 会明文打印 `access-tokens`**：`!include
    /run/agenix/github-token` 的方式下，token 对能运行 nix 的用户可见；
    本轮审计时它被打印到了对话里，**需要去 GitHub 轮换该 token**。

## 未完成 / 建议

1. **轮换 GitHub token**：`ghp_86dD…Vrl7G` 已在审计时被 `nix config show` 打印
   到对话里；去 GitHub 撤销并重新生成，替换 agenix 密文。
2. **清理 store / generation**：`/nix/store` 已 75G，system profile 有 50 个
   generation（最近 8 天），`/persistent` 79%。`nrs gc` 会保留最近 5 代并
   `nix-collect-garbage --delete-older-than 14d`；注意它会删掉旧 systemd
   generation（那几条 fallback 启动项会失效），需要保底就把 `NRS_KEEP` 调大。
3. **`/boot` 只剩 349MB**（一代约 85MB，保留 5 代）。紧的时候用
   `NRS_KEEP=3 nrs boot`，或 `nrs gc` 清旧代。
4. **持久化残留**：`nrs verify` 仍会列出一些未登记的历史文件（例如 SakuraCat、
   ELYTerminal、Steam/umu 运行库）；要么清理，要么加进对应应用模块的
   `aohg.persistence.*`。
5. **dsh-web 的 LLM 请求超时**：profiles/dsh.nix 已按 `networking.proxy` 注入
   `HTTP(S)_PROXY`；若日志仍超时，检查 `/etc/dsh/env` 是否包含代理变量。
6. **Mech 完整构建 / QEMU**：gen44 已完整构建并在真机运行；QEMU 集成测试、
   `mech-console` 的实际启动仍未验证。
7. **关机 unmount**：stage 2 已创建 `/bin/umount` 和 `/sbin/swapoff`，hook 返回
   非 0 让 helper 执行 `swapoff -a` + `umount -a -r`；`/nix`（以及来源
   `/persistent`）只能 remount 只读，因为 helper/plymouthd 还在 store 里运行。
8. **`lenovo_wmi_gamezone` platform_profile probe 失败**：`/sys/firmware/acpi/
   platform_profile` 不存在，power-profiles-daemon 只能管 CPU governor；要
   ACPI 性能模式得另找 Legion 的 WMI/legion-linux 方案。
9. 持续复核：scx、sshd、cron、sync.toml、nvtop iGPU、mpv、btrfs-wipe、
   impermanence、lact、virtualbox（Mech 已日常使用，换内核/驱动后重新核对）。
