# 怎么验证 nixos-dinit

分三层回归验证。当前 Mech 日常运行 dinit，Legion 仍保留 systemd 版 entry 作回退：

1. 自动测试（QEMU，几分钟）
2. Legion 文件系统 + 控制台启动（真机）
3. 桌面会话（greetd + turnstile + umbriel）

出问题随时可以从 systemd-boot 菜单切到另一套 entry。

## 1. 自动测试

```sh
cd dinit/modules/framework

nix-instantiate tests -A dinit          # 先求值，确认测试模块没有坏
nix-instantiate tests -A dinit-udev
nix-instantiate tests -A dinit-desktop
nix-instantiate tests -A dinit-user

nix-build tests -A dinit          # mdevd + core services（需要 KVM，运行 QEMU）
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
| `boot` | classic 启动路径不受影响 |

## 2. Legion 文件系统 + 控制台启动

先构建 **console-only** 变体（没有 greetd/umbriel，避免显卡问题干扰启动链）：

```sh
cd dinit
nix-build profiles/system.nix -A bootFiles \
  --arg profile ./hosts/Legion/profiles/console.nix
```

产物：

```
result/dinit/uki.efi
result/loader/entries/dinit.conf
result/install
```

看一下 entry：

```sh
cat result/loader/entries/dinit.conf
# title NixOS (Generation @GEN@ dinit UKI …)
# efi /dinit/gen-@GEN@/uki.efi
```

确认 UKI 和 installer 都在产物里：

```sh
ls -l result/dinit/uki.efi result/install
```

安装到 /boot（保留另一套 entry）：

```sh
./result-sys/sw/bin/nrs boot
ls /boot/loader/entries/           # 应该能看到 dinit-gen-N.conf
```

`nrs boot` 会构建、安装 UKI/entry、注册 generation；重启后 systemd-boot 菜单选
**NixOS (dinit)**。

> 构建必须在 Legion 上做，或者把 closure `nix copy` 过去：stage 1 会把
> `/nix` bind 到 `/persistent/nix`，store 路径必须在那个持久分区里。

启动后应该看到：

```
dinit-initrd: switch_root to /nix/store/.../init
dinit-stage2: systemConfig=/nix/store/...-dinit-system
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
pgrep -a systemd                  # 没有输出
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
cd dinit
nix-build profiles/system.nix -A bootFiles --arg profile ./hosts/Legion/profiles/dsh.nix
# 安装：./result-sys/sw/bin/nrs boot，然后重启选 dinit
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
dinit-initrd: /nix/store/...-dinit-system/init is not executable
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

登录密码：现在由 `dinit.stage2PreActivation` 从 agenix 密文解到
`/run/agenix/user-password`（`users.users.aohg.passwordFile` 指向它）。
`/persistent/secrets/user-password` 只剩离线回退，正常启动不依赖它。

需要 root shell 调试时，在 boot entry 的 `options` 里加 `dinit.rescue`，stage-2
会在 activation 之后直接给你一个 bash，不启动 dinit。

### 第三次真实失败：能登录但命令都找不到

现象：`login:` 能进，但 `ls`/`dinitctl` 全部 command not found。

原因：框架 的 `/etc/profile` 只 source `profile.d`，不像 NixOS 那样设置 PATH；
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

## 4. 回到另一套 entry

重启，systemd-boot 菜单选 systemd 版的 NixOS entry。dinit 没有改分区表、没有动
bootloader，只是多了一个 entry 和 /boot/dinit 下的 UKI。

## 5. 当前边界（会影响验证结果）

- **noctalia-greeter 已接**：profile 用 `greeterCommand`（noctalia-greeter）；
  `agreety --cmd start-umbriel` 只作为图形 greeter 失败后的回退。
- **NVIDIA**：profile 已开 `hardware.nvidia`（Legion 是 legacy_580/closed，
  Mech 是 open/latest）；两套都已在真机日常使用，换驱动或换机器后仍需重新核对
  `nvidia-smi` 和 DRM 设备。
- **固件/微码**：profile 带了 `linux-firmware` 和 intel-ucode；第一次启动前确认
  initrd 里真的有 `intel-ucode.img`（`prepend` 已接进脚本 stage-1）。
- **没有 LUKS/LVM**：按你的要求没做，profile 也不使用。
- **systemd-tmpfiles** 仍是独立工具，系统里没有 systemd 进程。
- **`nixos-rebuild switch`** 的 dinit 版只做 best-effort 的 `dinitctl reload`，
  服务定义变了建议重建/重启。

## 6. 真机验证通过的标准

- `cat /proc/1/comm` = `dinit`，`pgrep systemd` 为空；
- `dinitctl list` 没有 FAILED，`local-fs`、`dbusd`、`udevd`、`NetworkManager`、
  `polkitd`、`seatd`、`turnstiled`、`greetd` 都是 STARTED；
- `/`、`/home` 是 tmpfs，`/persistent` 是 xfs，`/nix` 是 bind，`/boot`、`/data` 挂上；
- 登录后 `dinitctl --user list` 能看到 `dbus` 和 `umbriel`；
- `umbriel` 进程在跑，能开一个 Wayland 客户端（例如 kitty / noctalia）；
- 重启回另一套 entry（systemd 版）一切正常。
