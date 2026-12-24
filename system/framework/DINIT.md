# framework 的 dinit 实现

framework 是一个纯 dinit 的 NixOS 式系统实现，参照成熟 dinit 发行版（Chimera
Linux、KaOS、Artix）的写法：

- 服务是手写的 `dinit-service(5)` 文件，由 `dinit.services` 渲染，统一进 `boot.d`；
- 用 Chimera 风格的 ordering target（`early-*`、`local-target`、`login-target`、
  `network.target`、`time-sync.target`）代替服务之间的硬编码依赖顺序；
- 一次性任务合并成 `rcboot`（KaOS/Chimera 的做法）；
- 设备管理用 udev（保留 systemd 的 udev 和 tmpfiles，和 KaOS 相同选择）；
- 用户会话用 turnstile（Chimera 的 `turnstiled` + `pam_turnstile`）；
- `dinit_*` 内核 cmdline 参数（`dinit_quiet`、`dinit_log_level` 等）与 Chimera 对齐。

stage 1、stage 2、core services、桌面会话（turnstile + umbriel）都在 dinit 上，
系统闭包里没有 systemd 进程。

下文路径如无特别说明，相对 `system/framework/`。

```
kernel
  └─ /init                 （modules/dinit/initrd.nix 生成的 shell 脚本）
       ├─ 挂 proc/sys/dev、modprobe、按 fileSystems 挂 root / 9p / bind
       │   （/dev/disk/by-* 用 blkid 解析，不依赖 initramfs 里的 udev）
       └─ switch_root → $systemConfig/init
            └─ dinit-stage2  （modules/dinit/default.nix）
                 ├─ 挂 /run、/tmp，修好 /var/run → /run
                 ├─ 跑 框架 activation（生成 /etc、用户、/run/current-system）
                 └─ exec dinit --system --system-mgr
                      └─ boot → boot.d/*
                           tmpfiles hostname sysctl modprobe remount-nix-store
                           local-fs suid-sgid-wrappers
                           udevd（+trigger/settle）或 mdevd（+coldplug）
                           dbusd polkitd seatd accounts-daemon NetworkManager
                           turnstiled greetd
```

登录之后：

```
greetd/noctalia-greeter
  └─ PAM session: pam_turnstile.so
       └─ turnstiled
            └─ dinit --user（服务目录 /etc/dinit/user + $HOME/.config/dinit.d）
                 ├─ boot → /etc/dinit/user/boot.d → dbus（session bus）
                 └─ start-umbriel（登录会话的 session command）
                      ├─ dinitctl --user start umbriel
                      │    └─ umbriel（ready 后发布 WAYLAND_DISPLAY 等）
                      └─ dinitctl --user start umbriel-session
                           └─ $HOME/.config/dinit.d/umbriel-session.d/*
```

## 文件

| 文件 | 作用 |
| --- | --- |
| `modules/dinit/default.nix` | `dinit.enable`、`dinit.services`；渲染系统服务、生成 `boot` + `boot.d`；stage-2 脚本；`dinit_*` cmdline 参数；`dinit.deviceWaits`；`boottime` 与 `/run/boot` 启动标记 |
| `modules/dinit/initrd.nix` | 脚本化 stage 1：挂 root + switch_root；by-uuid 用 blkid 解析 |
| `modules/dinit/services*.nix` | 原生系统服务（tmpfiles、udev/mdevd、dbus、polkit、seatd、greetd、NM、turnstiled、…）；early/local/login/network/time-sync targets；`single`/`recovery` |
| `modules/dinit/user.nix` | 用户 dinit 实例：turnstiled、`dinit.userServices`、session dbus、umbriel 服务、PAM、linger |
| `modules/dinit/switch-to-configuration.sh` | dinit 版 rebuild 脚本（`dinitctl reload`） |
| `tests/dinit*` | QEMU 测试：boot、udev、桌面栈、用户实例 |

## 系统服务

| 服务 | 说明 |
| --- | --- |
| `tmpfiles` | `systemd-tmpfiles --create --boot` 跑框架生成的 tmpfiles 规则 |
| `hostname` / `sysctl` / `modprobe` | 内核 hostname、sysctl、`boot.kernelModules` |
| `remount-nix-store` | `/nix/store` 只读 bind |
| `local-fs` | 设备管理器就绪后 `mount -a`（/boot、/data、/run/wrappers 等） |
| `suid-sgid-wrappers` | 生成 `/run/wrappers` |
| `boot-timing` | 把服务状态变化写到 `/run/boot/services.log`，供 `boottime` 生成启动耗时 |
| `udevd` + `udev-trigger` + `udev-settle` | `udevd --ready-notify=4`，`udevadm trigger/settle` |
| `mdevd` + `mdevd-coldplug` | `mdevd -D 4`，`ready-notification = pipefd:4` |
| `dbusd` | `dbus-daemon --system --nofork --print-address=4` |
| `polkitd` | polkitd，依赖 dbusd |
| `seatd` | `seatd -n 4 -u root -g seat` |
| `accounts-daemon` | accountsservice（noctalia-greeter 需要） |
| `NetworkManager` | `NetworkManager --no-daemon`，依赖 `network.target` |
| `turnstiled` | 登录/会话跟踪 + 启动每用户 dinit |
| `greetd` | greetd，依赖 dbusd/seatd |

设备管理器二选一：`services.mdevd` 或 `services.udev`；同时开会触发 assertion。
`modprobe` 对 mdevd 是 `waits-for` 软依赖，缺模块不会拖垮设备管理器。

系统服务日志由 `dinit.logDir` 控制，本仓库默认写入 `/var/log/dinit`；用户实例日志由 `dinit.userLogDir` 控制，默认写入 `~/.local/state/dinit`。`boottime` 读取 `/run/boot` 中的启动标记和服务计时。

### ordering targets

| target | 含义 |
| --- | --- |
| `early-prepare.target` | tmpfiles 完成 |
| `early-modules.target` | rcboot（modprobe/sysctl/keymap 等与启动顺序无关的 oneshot） |
| `early-fs-pre.target` / `early-fs-local.target` | 本地文件系统已挂载 |
| `early-devices.target` | 设备管理器冷插拔就绪 |
| `early-console.target` | 控制台/keymap 就绪 |
| `early-target` | 早期启动完成（服务可依赖它） |
| `local-target` | 本地系统就绪 |
| `login-target` | 登录链就绪（dbus/elogind/polkit/turnstiled） |
| `network.target` | 网络阶段开始（NetworkManager 依赖它；需要网络的服务依赖它） |
| `time-sync.target` | 时间同步服务已启动（chronyd） |

## 用户 dinit 实例与 umbriel

- turnstile 的 dinit backend 默认去 `/usr/lib/dinit.d/user` 找服务；本模块通过
  `/etc/turnstile/backend/dinit.conf` 改成：
  - 服务目录：`$HOME/.config/dinit.d`、`/etc/dinit/user`
  - 启动服务目录：`/etc/dinit/user/boot.d`（里面是 `dbus` 的链接）
- `dinit.turnstile.enable`（默认 true）控制 turnstiled 和 `pam_turnstile` 接线；
  `dinit.userServices` 渲染到 `/etc/dinit/user`；`boot = false` 的服务
  （umbriel、umbriel-session）只按需启动，不进 boot.d。
- session bus 监听 `$XDG_RUNTIME_DIR/bus`，turnstile 会把
  `DBUS_SESSION_BUS_ADDRESS=unix:path=...` 导出到登录环境。
- umbriel 的 dinit 用户服务由本模块生成（`type = process`、`ready-notification =
  pipevar:UMBRIEL_DINIT_READY_FD`、`depends-on: dbus`），`start-umbriel` 通过
  `dinitctl --user` 自动发现用户实例；`dinit.umbriel.package` 指向 umbriel 包。
- 用户 dinit 实例启动时会先建 `$HOME/.config/dinit.d/{boot.d,umbriel-session.d}`。

## 调试参数

内核 cmdline 上可以临时加（不需要重建）：

| 参数 | 作用 |
| --- | --- |
| `dinit_quiet=0` | 关闭 dinit 的 quiet 模式（显示服务启动/停止） |
| `dinit_log_level=<level>` | 设置 dinit 日志级别 |
| `dinit_console_level=<level>` | 设置控制台日志级别 |
| `dinit_log_file=<path>` | 覆盖 dinit 日志文件 |
| `dinit_auto_recovery=1` | 打开 dinit 的 `--auto-recovery` |
| `dinit.rescue` | 在 stage 2 进入 root rescue shell（不启动 dinit） |

## 测试

在 `framework` 目录执行：

```sh
nix-build tests -A dinit          # mdevd + core services
nix-build tests -A dinit-udev     # udev 路线
nix-build tests -A dinit-desktop  # seatd + polkit + accounts-daemon + greetd
nix-build tests -A dinit-user     # turnstiled → dinit --user → session dbus → umbriel 服务
```

`dinit-user` 里用 `su - aohg` 打开一个 PAM session，验证：

- `/run/user/1000/dinitctl` 出现（turnstiled 起了用户 dinit）
- `/run/user/1000/bus` 出现，`dinitctl --socket-path ... is-started dbus`
- `su - aohg -c 'dinitctl --user list'` 成功（start-umbriel 的探测方式）
- `/etc/dinit/user/umbriel` 等文件存在

## 已经踩过的坑

- `/init` 的 shebang 解释器必须在 initramfs 里：`pkgs.writeShellScript` 用
  `pkgs.runtimeShell`（非交互 bash），initrd 的 `pathEnv` 要显式带
  `pkgs.bashNonInteractive`。
- initramfs 根里没有 `/proc`、`/sys`、`/dev` 目录，`mount` 前必须 `mkdir -p`。
- `poweroff`/`reboot` 由 dinit 包提供；PATH 里要让 dinit 的关机工具优先，用
  `lib.hiPrio cfg.package`。
- 框架的 activation 必须在 dinit 之前跑，否则 `/etc/dinit.d` 不存在。
- stage 1 必须先把 `/run` 挂成 tmpfs，再挂 `/run/wrappers`；否则 stage 2 在
  `/run` 上再挂 tmpfs 会把 `/run/wrappers` 盖掉。
- 用户服务目录不能放在 `/etc/dinit.d/user`：`/etc/dinit.d` 整个是指向 store 的
  符号链接，不能再往里创建子目录；改用 `/etc/dinit/user`。
- turnstile backend 的配置目录是 `/etc/turnstile/backend/dinit.conf`（不是
  `/etc/turnstile/dinit.conf`）；否则 backend 用默认的 `/usr/lib` 路径，用户服务
  全部找不到。
- turnstile backend 用 `cat`/`mkdir`/`dinit`，需要 PAM 环境里有 PATH；
  `/etc/pam.d/turnstiled` 要加 `pam_env.so`，否则报 `cat: not found`。
- `/etc/pam.d/turnstiled` 的 auth 栈必须有实现 `pam_setcred` 的模块（`pam_unix`），
  否则 turnstiled 报 `pam_setcred: Failure setting user credentials`，用户实例
  根本不会启动。
- `dinit` 的 `depends-on` 是硬依赖：一个 oneshot 失败会让依赖它的服务全部
  FAILED。调试先看 `dinitctl catlog <service>`。
- 测试驱动的 `wait_for_console_text` 按行匹配；agetty 的 `login:` 没有换行。
- `chown -f` 在只读文件系统上仍然返回非 0，`set -e` 下会让 remount 脚本失败。
- `mount -a` 的退出码 64 表示“部分成功、部分失败”。tmpfs 根上 `/boot`、`/data`
  的挂载点不存在时就会这样；`local-fs` 必须先 `mkdir -p` 所有挂载点，并且不要
  因为个别挂载失败就阻塞 wrappers/dbus。
- 登录失败先看密码：`users.users.<name>.passwordFile` 指向的哈希文件必须在
  activation 时存在；agenix 没移植时要手动放到 `/persistent`。
- 能登录但命令都找不到：框架的 `/etc/profile` 不设置 PATH，`login` 又可能先用
  内置默认 PATH，`pam_env` 的 `DEFAULT` 不会覆盖它。用 profile.d/bashrc 补
  PATH，并用 `security.pam.environment.PATH.override` 强制 PAM 会话的 PATH。
- 脚本 stage-1 必须加载 `boot.initrd.availableKernelModules`，不能只加载
  `kernelModules`：没有 udev/mdevd 热插拔时 `nvme`/`ahci` 不会自己出现，
  `blkid -U` 找不到设备，mount 会报 `can't lookup blockdev`，后面连带
  `/nix` bind 和 stage-2 init 都失败。

## 已知边界

- stage 1 只支持简单文件系统（tmpfs/ext4/xfs/btrfs/9p/bind）；需要 LUKS/LVM
  时得额外写 stage-1 脚本。
- `systemd-tmpfiles` 仍是 systemd 包里的独立工具（KaOS 也保留）；系统里没有
  systemd 进程。
- 本仓库以 `nrs` 作为构建/安装入口；`nrs switch` 只做尽力而为的热切换，完整原子性以一次启动为边界，使用 `nrs boot` + 重启，详见
  [atomic-updates.md](../../docs/atomic-updates.md)。
- 服务直接使用 `dinit.services.<name>`；当前仓库不再提供 `dinit.legacy` 兼容层，
  新服务不要按 systemd 的 `systemd.services` 语义编写。

## 重启/关机

`loginctl reboot`、`loginctl poweroff` 可以正常使用，而且是干净的 dinit 关机：

- elogind 处理 `org.freedesktop.login1.reboot` 时先跑
  `/etc/elogind/system-shutdown`（或编译期路径）里的钩子脚本，然后
  `execlp("reboot")`；
- 本系统的 `PATH` 里 `/run/current-system/sw/bin/reboot` 指向
  **dinit 的 shutdown 二进制**（`dinit` 包提供 reboot/poweroff/shutdown
  三个同名符号链接），所以请求最终交给 dinit，由它停止服务、卸载文件系统
  后再重启，不会绕过 PID 1；
- 当前活动会话可以通过 polkit 直接授权，不需要 sudo。
