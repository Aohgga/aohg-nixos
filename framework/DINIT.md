# nixos-dinit：把 finit 换成 dinit

这个目录是 finix 的副本，目标是让整台机器**只有 dinit**，不再运行 finit。
当前状态：stage 1、stage 2、core services、桌面会话（turnstile + umbriel）都在
dinit 上；测试配置的系统闭包里 `finit` 引用为 0。

```
kernel
  └─ /init                 （modules/dinit/initrd.nix 生成的 shell 脚本）
       ├─ 挂 proc/sys/dev、modprobe、按 fileSystems 挂 root / 9p / bind
       │   （/dev/disk/by-* 用 blkid 解析，不依赖 initramfs 里的 udev）
       └─ switch_root → $systemConfig/init
            └─ dinit-stage2  （modules/dinit/default.nix）
                 ├─ 挂 /run、/tmp，修好 /var/run → /run
                 ├─ 跑 finix activation（生成 /etc、用户、/run/current-system）
                 └─ exec dinit --system --system-mgr
                      └─ boot → boot.d/*
                           tmpfiles hostname sysctl modprobe remount-nix-store
                           local-fs suid-sgid-wrappers
                           mdevd（+coldplug）或 udevd（+trigger/settle）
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

## 改了什么

| 文件 | 作用 |
| --- | --- |
| `modules/dinit/default.nix` | `dinit.enable`、`dinit.services`；渲染系统服务、生成 `boot` + `boot.d`；stage-2 脚本 |
| `modules/dinit/initrd.nix` | 脚本化 stage 1：挂 root + switch_root；by-uuid 用 blkid 解析 |
| `modules/dinit/services.nix` | 原生系统服务（tmpfiles、udev/mdevd、dbus、polkit、seatd、greetd、NM、turnstiled、…） |
| `modules/dinit/user.nix` | 用户 dinit 实例：turnstiled、`dinit.userServices`、session dbus、umbriel 服务、PAM |
| `modules/dinit/switch-to-configuration.sh` | dinit 版 rebuild 脚本（`dinitctl reload`） |
| `legion-dinit/hosts/legion/` | 按 aohg-nixos 的 Legion 配置写的 profile（tmpfs 根、/persistent、无 LUKS/LVM） |
| `tests/dinit*` | QEMU 测试：boot、udev、桌面栈、用户实例 |
| `modules/finit/*.nix` | dinit 模式下不渲染 `/etc/finit.d`、不安装 finit；选项保留给配置层 |
| `modules/system/nixos-compat.nix` | `systemd-tmpfiles` shim 在 dinit 模式下指向真正的 systemd-tmpfiles |
| `modules/boot/default.nix` | 修了只读 `/nix/store` 上 `chown -f` 仍退出 1 的问题 |
| `modules/system/activation/default.nix` | dinit 模式选择 dinit 版 switch-to-configuration |

## 系统服务

| 服务 | 说明 |
| --- | --- |
| `tmpfiles` | `systemd-tmpfiles --create --boot` 跑 finix 生成的 tmpfiles 规则 |
| `hostname` / `sysctl` / `modprobe` | 内核 hostname、sysctl、`boot.kernelModules` |
| `remount-nix-store` | `/nix/store` 只读 bind |
| `local-fs` | 设备管理器就绪后 `mount -a`（/boot、/data、/run/wrappers 等） |
| `suid-sgid-wrappers` | 生成 `/run/wrappers` |
| `mdevd` + `mdevd-coldplug` | `mdevd -D 4`，`ready-notification = pipefd:4` |
| `udevd` + `udev-trigger` + `udev-settle` | `udevd --ready-notify=4`，`udevadm trigger/settle` |
| `dbusd` | `dbus-daemon --system --nofork --print-address=4` |
| `polkitd` | polkitd，依赖 dbusd |
| `seatd` | `seatd -n 4 -u root -g seat` |
| `accounts-daemon` | accountsservice（noctalia-greeter 需要） |
| `NetworkManager` | `NetworkManager --no-daemon` |
| `turnstiled` | 登录/会话跟踪 + 启动每用户 dinit |
| `greetd` | greetd，依赖 dbusd/seatd |

设备管理器二选一：`services.mdevd` 或 `services.udev`；同时开会触发 assertion。
`modprobe` 对 mdevd 是 `waits-for` 软依赖，缺模块不会拖垮设备管理器。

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
- profile 里 pin 了 umbriel 0.1.0（`fetchFromGitHub`，rev 8cdbef…），nixpkgs 里的
  旧版没有 dinit 支持；`start-umbriel` 0.1.0 会通过 `dinitctl --user` 启动
  `umbriel` / `umbriel-session`。
- 用户 dinit 实例启动时会先建 `$HOME/.config/dinit.d/{boot.d,umbriel-session.d}`。
- umbriel 的 dinit 用户服务由本模块生成（`type = process`、`ready-notification =
  pipevar:UMBRIEL_DINIT_READY_FD`、`depends-on: dbus`），`start-umbriel` 通过
  `dinitctl --user` 自动发现用户实例；`dinit.umbriel.package` 指向 umbriel 包。

## 测试

```sh
nix-build tests -A dinit          # mdevd + core services
nix-build tests -A dinit-udev     # udev 路线
nix-build tests -A dinit-desktop  # seatd + polkit + accounts-daemon + greetd
nix-build tests -A dinit-user     # turnstiled → dinit --user → session dbus → umbriel 服务
nix-build tests -A boot           # finit 原路径，无回归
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
- `poweroff`/`reboot` 同时由 finit 和 dinit 提供；PATH 里 finit 会赢，用
  `lib.hiPrio cfg.package` 让 dinit 的关机工具优先。
- finix 的 activation 必须在 dinit 之前跑，否则 `/etc/dinit.d` 不存在。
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
- 能登录但命令都找不到：finix 的 `/etc/profile` 不设置 PATH，`login` 又可能先用
  内置默认 PATH，`pam_env` 的 `DEFAULT` 不会覆盖它。用 profile.d/bashrc 补
  PATH，并用 `security.pam.environment.PATH.override` 强制 PAM 会话的 PATH。
- 脚本 stage-1 必须加载 `boot.initrd.availableKernelModules`，不能只加载
  `kernelModules`：没有 udev/mdevd 热插拔时 `nvme`/`ahci` 不会自己出现，
  `blkid -U` 找不到设备，mount 会报 `can't lookup blockdev`，后面连带
  `/nix` bind 和 stage-2 init 都失败。

## Legion profile

`legion-dinit/hosts/legion/` 按 `hosts/Legion` 写：

- `/`、`/home` 是 tmpfs（各 25%）；`/persistent` 是 xfs（by-uuid）；
  `/nix` bind 自 `/persistent/nix`；`/boot` vfat；`/data` xfs。
- 没有 LUKS/LVM；`swapDevices = []`。
- `services.udev`、NetworkManager、openssh、polkit、seatd、accounts-daemon、
  greetd、turnstiled、umbriel 用户服务。
- greeter 暂时是 `agreety --cmd start-umbriel`；noctalia-greeter 在外部 flake 里，
  接进来后把 `services.greetd.settings.default_session.command` 换掉即可。
- 已按真机配置打开 `hardware.nvidia`（legacy_580、closed、modesetting）、
  `hardware.graphics`（Intel media driver + vulkan-loader）、intel-ucode 和
  linux-firmware。NVIDIA 模块在 stage 2 由 modprobe 加载，不在 initrd 里。
- `legion-dinit/hosts/legion/profiles/console.nix` 是第一次启动用的控制台变体（关掉 greetd/umbriel，
  起 tty1/ttyS0 的 getty）。

## 已知边界

- stage 1 只支持简单文件系统（tmpfs/ext4/xfs/btrfs/9p/bind）；按用户配置不需要
  LUKS/LVM。
- `systemd-tmpfiles` 仍是 systemd 包里的独立工具（KaOS 也保留）；系统里没有
  systemd 进程。
- NVIDIA 驱动已经按配置接上，但没有在真机上验证过；固件通过 activation 设置的
  kernel firmware path 从 store 加载，initrd 里只有 intel-ucode。
- noctalia-greeter / noctalia shell 需要从外部 flake 接进来。
- `nixos-rebuild switch` 的 dinit 版只做 best-effort 的 `dinitctl reload`。

## 下一步

1. 把 noctalia-greeter 和 umbriel 的 flake 输入接进 profile，真机验证图形登录。
2. 按 [VERIFY.md](./VERIFY.md) 在 Legion 上做 console → desktop 两级验证。
3. pipewire/wireplumber 用户服务（同样用 `dinit.userServices`）。

## UKI 启动（可选）

除了 `bzImage + initrd` 的经典启动项，构建（`legion-dinit/profiles/legion-system.nix`）
还会生成统一的 EFI 镜像 `uki.efi`（kernel + initrd + cmdline + os-release + `.splash`）：

- `nix-build profiles/legion-system.nix -A uki` 单独构建；
- `result/dinit/uki.efi` 会在 `nrs boot` / `nrs boot-uki` 时一起安装；
- `nrs boot-uki` 额外写入 `/boot/loader/entries/dinit-uki-gen-N.conf`
  （`efi /dinit/gen-N/uki.efi`）并设为默认，经典条目仍保留在菜单；
- `.splash` 是 systemd-stub 在 initrd 运行前显示的 1280x720 位图
  （NixOS 雪花），之后由 initrd 里的 plymouth（bgrt 主题）接管；
- UKI 未签名；配合 Secure Boot 需要给 `ukify build` 加
  `--secureboot-private-key/--secureboot-certificate`（或构建后用 sbsign 签名）；
- 每个 generation 的 UKI 约 58MB（kernel 14M + initrd 41M），`nrs` 默认保留
  5 代，`/boot` 只有 1G，空间紧张时把 nrs 里的 `KEEP` 调小。

## 包来源（无硬编码 store 路径）

所有之前从旧 NixOS 系统借用的 store 路径都已替换：

- `steam`、`gpu-screen-recorder`、`qtengine` → 直接用 nixpkgs（qtengine 从 0.2.3 升到 0.2.4）；
- `luciole`、`appimage-manager`、`dsh` → 加到 `.tack` 的 pin，源码构建；
  appimage-manager 的 FHS rootfs 从它的 flake 复制到 `legion-dinit/pkgs/appimage-fhs-rootfs.nix`；
- dsh 用 deepseek-harness 的 overlay + 它自己的 nixpkgs（钉在 flake.lock）构建，
  系统 nix 设置里加了 `https://deepseek-harness-nix.cachix.org` 作为 substituter；
- `qtengine-config.json` 已作为普通文件放进 `hosts/legion/desktop/`。

仓库里已经不再有 `/nix/store/...` 字面量（`grep -rn '/nix/store/' --include=*.nix` 为空）。

## 重启/关机

`loginctl reboot`、`loginctl poweroff` 可以正常使用，而且**是干净的 dinit 关机**：

- elogind 处理 `org.freedesktop.login1.reboot` 时先跑
  `/etc/elogind/system-shutdown`（或编译期路径）里的钩子脚本，然后
  `execlp("reboot")`；
- 本系统的 `PATH` 里 `/run/current-system/sw/bin/reboot` 指向
  **dinit 的 shutdown 二进制**（`dinit` 包提供 reboot/poweroff/shutdown
  三个同名符号链接），所以请求最终交给 dinit，由它停止服务、卸载文件系统
  后再重启，不会绕过 PID 1；
- 当前活动会话可以通过 polkit 直接授权，不需要 sudo。
