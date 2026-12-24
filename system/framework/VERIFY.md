# 怎么验证 nixos-dinit

分三层回归验证。Legion、Mech、TB321FU 均使用 dinit；当前 Mech 已在新结构上运行，Legion 与 TB321FU 仍需在各自设备上确认：

1. 自动测试（QEMU，几分钟）
2. 主机文件系统 + 控制台启动（真机）
3. 桌面会话（greetd + turnstile + umbriel）

出问题时可以从 systemd-boot 菜单切到上一代 dinit entry。

## 1. 自动测试

```sh
cd system/framework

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

## 2. 主机文件系统 + 启动链

构建主机 bootFiles（以 Legion 为例）：

```sh
cd system
nix-build profiles/system.nix -A bootFiles \
  --arg profile ../hosts/Legion/default.nix
```

等价的主机命令是 `nrs build`；它使用当前 `hosts/<Host>/default.nix` 构建。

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

安装到 /boot：

```sh
nrs boot
ls /boot/loader/entries/           # 应该能看到 dinit-gen-N.conf
```

`nrs boot` 会构建、安装 UKI/entry、注册 generation；新启动项的 generation 使用 NixOS system profile 世代号。重启后 systemd-boot 菜单选
**NixOS (dinit)**。

> 构建必须在目标主机上做，或者把 closure `nix copy` 过去：stage 1 会把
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
                                  # 普通用户直接 dinitctl 是 per-user 实例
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

重启进入 dinit 后检查桌面会话：

完整 profile 的链路：

```
greetd
  └─ noctalia-greeter（默认 greeter；未配置图形 greeter 时回退 agreety）
       └─ PAM → pam_turnstile
            └─ turnstiled → dinit --user
                 └─ start-umbriel → umbriel + umbriel-session
```

登录 `aohg` 后检查：

```sh
dinitctl --user list                       # dbus、dbus-setenv、pipewire*、wireplumber、fcitx5、noctalia、umbriel
dinitctl --user status umbriel
dinitctl --user status umbriel-session
dinitctl --user status pipewire
wpctl status                               # 音频（pipewire + wireplumber）
echo "$XDG_RUNTIME_DIR"                    # /run/user/1000
echo "$DBUS_SESSION_BUS_ADDRESS"           # unix:path=/run/user/1000/bus
pgrep -a umbriel
pgrep -a greetd
pgrep -a noctalia-greeter
pgrep -a turnstiled
ls -l /dev/dri
nvidia-smi                                 # 驱动是否真的加载
```

greeter 固定在 **tty1**（`terminal.vt = 1`）；"next" 在测试里会挑到 tty2，
屏幕上看起来就像“没有 greeter”。tty2 上有一个 fallback getty，greeter 出问题时
`Ctrl+Alt+F2` 可以登录排查。

当前主机配置默认使用 noctalia-greeter；agreety 只作为没有图形 greeter 时的模块回退。登录后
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

## 4. 回到上一代 dinit entry

重启，systemd-boot 菜单选上一代 `dinit-gen-*.conf`。dinit 没有改分区表、没有动
bootloader 的其他 entry。

新启动项的 generation 与 NixOS `system` profile 世代号一致；旧独立编号条目会在保留窗口内继续存在，随后退出。

## 5. 当前边界（会影响验证结果）

- **noctalia-greeter**：当前主机通过 `services.displayManager.noctalia-greeter` 配置 greeter；`agreety` 只作为未配置图形 greeter 时的模块回退。
- **NVIDIA**：硬件配置按主机开启（Legion 是 legacy_580/closed，Mech 是 open/latest）；换驱动或换机器后仍需重新核对 `nvidia-smi` 和 DRM 设备。
- **固件/微码**：主机配置提供 `linux-firmware` 和 Intel 微码；第一次启动前确认 initrd 中有对应微码文件。
- **没有 LUKS/LVM**：当前主机配置不使用。
- **systemd-tmpfiles** 仍是独立工具，系统里没有 systemd 进程。
- **`nrs switch`** 只做热切换；内核、initrd、PID 1 或完整用户态变化使用 `nrs boot` + 重启，见 [atomic-updates.md](../../docs/atomic-updates.md)。

## 6. 真机验证通过的标准

- `cat /proc/1/comm` = `dinit`，`pgrep systemd` 为空；
- `dinitctl list` 没有 FAILED，`local-fs`、`dbusd`、`udevd`、`NetworkManager`、`polkitd`、`turnstiled`、`greetd` 以及配置启用的 `logind`/`seatd` 都是 STARTED；
- 按主机的 filesystem 配置核对挂载；Mech 使用 btrfs 根和 wipe，Legion 使用 tmpfs 根 `/`、`/home` 与 xfs `/persistent`，`/boot`、`/data` 等按主机配置，`/nix` 使用 bind 或独立 btrfs 子卷；
- 登录后 `dinitctl --user list` 能看到 `dbus`、`umbriel` 及用户会话服务；
- `umbriel` 进程在跑，能开一个 Wayland 客户端（例如 kitty / noctalia）；
- `nrs list` 中新启动项的 generation 与 NixOS `system` profile 世代号一致；
- 重启回上一代 dinit entry 一切正常。
