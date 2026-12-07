# 怎么验证 nixos-dinit

分三层验证，别一上来就把它当日常系统启动：

1. 自动测试（QEMU，几分钟）
2. Legion 文件系统 + 控制台启动（真机，第一次）
3. 桌面会话（greetd + turnstile + umbriel）

出问题随时可以从 systemd-boot 菜单回到原来的 NixOS entry。

## 1. 自动测试

```sh
cd nixos-dinit/nixos-dinit

nix-build tests -A dinit          # mdevd + core services
nix-build tests -A dinit-udev     # udev
nix-build tests -A dinit-desktop  # seatd + polkit + accounts-daemon + greetd
nix-build tests -A dinit-user     # turnstiled → dinit --user → dbus → umbriel 服务
nix-build tests -A boot           # 原测试路径，确认没有回归
```

对应验证的内容：

| 测试 | 验证点 |
| --- | --- |
| `dinit` | 脚本 stage-1、activation、PID 1 = dinit、tmpfiles/mdevd/dbus/getty |
| `dinit-udev` | udev 冷插拔、`udevadm info`、dbus、getty |
| `dinit-desktop` | polkitd/seatd/accounts-daemon/greetd 都能起来 |
| `dinit-user` | PAM → turnstiled → `dinit --user` → session dbus；`dinitctl --user list`；umbriel 服务文件 |
| `boot` | finit 路径不受影响 |

## 2. Legion 文件系统 + 控制台启动

先构建 **console-only** 变体（没有 greetd/umbriel，避免显卡问题干扰启动链）：

```sh
nix-build legion-dinit/profiles/legion-system.nix -A bootFiles \
  --arg profile ./hosts/legion/profiles/console.nix
```

产物：

```
result/dinit/bzImage
result/dinit/initrd
result/loader/entries/dinit.conf
```

看一下 entry：

```sh
cat result/loader/entries/dinit.conf
# options console=tty0 loglevel=4 init=/nix/store/...-finix-system/init
```

确认 `init=` 指向的路径存在（构建会把它带进 closure）：

```sh
ls -l "$(sed -n 's/.*init=\([^ ]*\).*/\1/p' result/loader/entries/dinit.conf)"
```

本机已经实际构建过这套产物（2026-12-06）：

```
bzImage  14 MB
initrd   33 MB   # 第一段 cpio 是 intel-ucode，GenuineIntel.bin
init     -> .../dinit-stage2  （entry 里的 init= 路径存在）
```

装到 /boot（保留原 NixOS entry）：

```sh
sudo mkdir -p /boot/dinit
sudo cp result/dinit/bzImage result/dinit/initrd /boot/dinit/
sudo cp result/loader/entries/dinit.conf /boot/loader/entries/
bootctl list      # 应该能看到 "NixOS (dinit)"
```

重启，systemd-boot 菜单选 **NixOS (dinit)**。

> 构建必须在 Legion 上做，或者把 closure `nix copy` 过去：stage 1 会把
> `/nix` bind 到 `/persistent/nix`，store 路径必须在那个持久分区里。

启动后应该看到：

```
dinit-initrd: switch_root to /nix/store/.../init
dinit-stage2: systemConfig=/nix/store/...-finix-system
dinit-stage2: handing PID 1 to dinit
...
machine login:
```

在 tty1（或串口 ttyS0）登录 `aohg`，然后检查：

```sh
cat /proc/1/comm                  # dinit
sudo dinitctl list               # 所有服务；重点看有没有 FAILED
                                  # 普通用户直接 dinitctl 是 per-user 实例，
                                  # console 变体没开 turnstile，所以没有 socket
sudo dinitctl status local-fs    # /boot /data /run/wrappers
findmnt /nix /persistent /home    # 布局对不对
mount | grep -E 'persistent|nix|home'
systemctl                         # command not found
pgrep -a finit                    # 没有输出
journalctl                        # command not found
```

如果某个服务 `[FAILED]`：

```sh
sudo dinitctl catlog <service>
sudo dinitctl status <service>
```

常见项：

| 现象 | 检查 |
| --- | --- |
| `mount: ... can't lookup blockdev` + `/init is not executable` | stage 1 没加载 nvme/ahci，`/dev/disk/by-uuid` 解析失败。用新 initrd（会加载 `availableKernelModules`）；还报就看屏幕上的 block devices / blkid 诊断，核对 UUID |
| `Failed to execute /init (-2)` | initrd 里缺解释器；本仓库已带 `bashNonInteractive`，确认用的是新 initrd |
| stage-1 挂 root 失败 | `/persistent` 的 UUID 是否和 profile 一致；`blkid` 能否看到 |
| `/boot`、`/data` 没挂上 | `local-fs` 是否在 udev-settle 之后跑；`dinitctl catlog local-fs` |
| `polkitd`/`NetworkManager` FAILED | `dbusd` 是否 STARTED；`dinitctl catlog dbusd` |
| 没有 login 提示 | getty 的 tty 是否是 tty1/ttyS0；`dinitctl catlog getty-tty1` |

## 3. 桌面会话

console 变体验证通过后，再构建完整 profile：

```sh
nix-build legion-dinit/profiles/legion-system.nix -A bootFiles
# 覆盖 /boot/dinit 和 entry，重启选 finix (dinit)
```

完整 profile 的链路：

```
greetd (agreety --cmd start-umbriel)
  └─ PAM → pam_turnstile
       └─ turnstiled → dinit --user
            └─ start-umbriel → umbriel + umbriel-session
```

登录 `aohg` 后检查：

```sh
dinitctl --user list                       # dbus、dbus-setenv、pipewire*、umbriel
dinitctl --user status umbriel
dinitctl --user status umbriel-session
dinitctl --user status pipewire
wpctl status                               # 音频（pipewire + wireplumber）
echo "$XDG_RUNTIME_DIR"                    # /run/user/1000
echo "$DBUS_SESSION_BUS_ADDRESS"           # unix:path=/run/user/1000/bus
pgrep -a umbriel
pgrep -a greetd
pgrep -a turnstiled
ls -l /dev/dri
nvidia-smi                                 # 驱动是否真的加载
```

greeter 固定在 **tty1**（`terminal.vt = 1`）；"next" 在测试里会挑到 tty2，
屏幕上看起来就像“没有 greeter”。tty2 上有一个 fallback getty，greeter 出问题时
`Ctrl+Alt+F2` 可以登录排查。

注意：这里用的是 agreety（文本 greeter），还不是 noctalia-greeter。登录后
`start-umbriel` 会通过 `dinitctl --user` 启动 umbriel + umbriel-session；
dbus 会话总线由用户 dinit 的 `dbus` 服务提供，`dbus-setenv` 把地址写进
dinit 用户环境，pipewire/wireplumber/pipewire-pulse 也在用户 dinit 的 boot.d 里。

如果 `umbriel` 起不来：

```sh
dinitctl --user catlog umbriel
sudo dinitctl catlog greetd
```

最可能是 DRM/NVIDIA（见下面的边界），也可能是 `start-umbriel` 没找到用户实例：

```sh
dinitctl --user list                       # 连不上就是 turnstile/PAM 的问题
```

### 已遇到的真实失败（2026-12-06）

现象：

```
mount: /newroot/persistent: fsconfig() failed /dev/disk/by-uuid/...: can't lookup blockdev
dinit-initrd: /nix/store/...-finix-system/init is not executable
```

原因：脚本 stage-1 一开始只 `modprobe` 了 `boot.initrd.kernelModules`（profile 里是空），
没有加载 `boot.initrd.availableKernelModules` 里的 `nvme`/`ahci`。磁盘模块没加载，
`/dev/nvme*` 不存在，`blkid -U` 找不到 UUID，只好把 `/dev/disk/by-uuid/...` 原样交给
mount，于是报 `can't lookup blockdev`；`/persistent` 没挂上，`/nix` bind 也就没了，
最后才报 init 不可执行。

修复：stage-1 现在会加载 `availableKernelModules ++ kernelModules`，并且在
解析失败时把可见块设备和 `blkid` 输出打到控制台；mount/bind 失败会直接掉到 shell，
不会再被后面的 init 报错盖住。

用 QEMU + 一块 UUID 为 `b35e382a-...` 的 xfs 盘验证过：`/persistent` 能挂上，
只剩测试镜像里没有 `/persistent/nix` 导致 bind 失败（真机上该目录存在）。

### 第二次真实失败：local-fs 退出 64

现象：

```
dinit: Service local-fs command failed with exit code 64
[FAILED] local-fs
[FAILED] suid-sgid-wrappers
[FAILED] dbusd
[FAILED] accounts-daemon
[FAILED] NetworkManager
[FAILED] polkitd
```

`mount(8)` 的退出码 64 是“部分挂载成功、部分失败”。原因是根是 tmpfs，
`/boot` 和 `/data` 的挂载点目录根本不存在，`mount -a` 对这两项报
“mount point does not exist”，于是 64；`local-fs` 失败又连带把依赖它的
wrappers → dbus → NM/polkit 全部拖死。

修复：

- `local-fs` 先把 `fileSystems` 里的所有挂载点 `mkdir -p`（/boot、/data 现在有目录了），
  再 `mount -a -v`，把输出打到控制台；
- 即使有个别挂载失败，`local-fs` 也 `exit 0`，不再拖垮服务；
- dbus 对 `suid-sgid-wrappers` 从 `depends-on` 改成 `waits-for`，wrapper 失败不影响
  session bus。

登录密码：`Login incorrect` 是因为 agenix 没移植，`users.users.aohg.passwordFile`
指向了 `/persistent/secrets/user-password`。第一次启动前在 NixOS 里执行：

```sh
sudo mkdir -p /persistent/secrets
sudo cp /run/agenix/user-password /persistent/secrets/user-password
sudo chmod 600 /persistent/secrets/user-password
```

需要 root shell 调试时，在 boot entry 的 `options` 里加 `dinit.rescue`，stage-2
会在 activation 之后直接给你一个 bash，不启动 dinit。

### 第三次真实失败：能登录但命令都找不到

现象：`login:` 能进，但 `ls`/`dinitctl` 全部 command not found。

原因：finix 的 `/etc/profile` 只 source `profile.d`，不像 NixOS 那样设置 PATH；
而 `login(1)` 可能在 PAM 之前就把 PATH 设成内置默认值（`/usr/local/bin:/bin:/usr/bin`），
`pam_env` 的 `DEFAULT` 不会覆盖已有值。于是 shell 的 PATH 里没有
`/run/current-system/sw/bin`。

临时救急（`echo` 是内建命令，可以用）：

```sh
echo "$PATH"
export PATH=/run/current-system/sw/bin:/run/wrappers/bin:$PATH
ls /run/current-system/sw/bin | head
```

修复：

- `/etc/profile.d/00-nixos-dinit-path.sh` 和 `/etc/bashrc` 在 PATH 缺系统路径时补上；
- `security.pam.environment.PATH.override` 强制所有 PAM 会话（login/greetd/sshd/su）
  使用 `/run/wrappers/bin:/etc/profiles/per-user/$USER/bin:/run/current-system/sw/bin`。

## 4. 回到 NixOS

重启，systemd-boot 菜单选原来的 NixOS entry。dinit 没有改分区表、没有动
bootloader，只是多了一个 entry 和 /boot/dinit 下的两个文件。

## 5. 当前边界（会影响验证结果）

- **noctalia-greeter 还没接**：profile 里用的是 `agreety --cmd start-umbriel`。
  要验证你实际的 greeter，需要把外部 flake 的包接进 finix 求值。
- **NVIDIA**：profile 已开 `hardware.nvidia`（legacy_580、closed、modesetting），
  但 NVIDIA 内核模块、udev 规则、initrd 里的固件还没有在真机上验证过。
- **固件/微码**：profile 带了 `linux-firmware` 和 intel-ucode；第一次启动前确认
  initrd 里真的有 `intel-ucode.img`（`prepend` 已接进脚本 stage-1）。
- **没有 LUKS/LVM**：按你的要求没做，profile 也不使用。
- **systemd-tmpfiles** 仍是独立工具，系统里没有 systemd 进程。
- **`nixos-rebuild switch`** 的 dinit 版只做 best-effort 的 `dinitctl reload`，
  服务定义变了建议重建/重启。

## 6. 真机验证通过的标准

- `cat /proc/1/comm` = `dinit`，`pgrep finit` 为空；
- `dinitctl list` 没有 FAILED，`local-fs`、`dbusd`、`udevd`、`NetworkManager`、
  `polkitd`、`seatd`、`turnstiled`、`greetd` 都是 STARTED；
- `/`、`/home` 是 tmpfs，`/persistent` 是 xfs，`/nix` 是 bind，`/boot`、`/data` 挂上；
- 登录后 `dinitctl --user list` 能看到 `dbus` 和 `umbriel`；
- `umbriel` 进程在跑，能开一个 Wayland 客户端（例如 kitty / noctalia）；
- 重启回 NixOS 一切正常。
