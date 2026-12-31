# 升级与回归

## 版本来源

- nixpkgs 和 flake 输入固定在 `npins/sources.json`，由 `npins update` 更新。
- Dinit、turnstile、nixpkgs 中的软件版本跟随 nixpkgs pin。
- 本地维护的包在 `pkgs/`，需要跟上游版本走的包列在 `pkgs/updatable.txt`，可用 `nrs bump <pkg>` 单独更新。
- 未列入 `pkgs/updatable.txt` 的本地预编译包（例如 TB321FU 的 `denial`、`droidloom`）不会随 `nrs update` 自动更新；需要按上游 release 手动更新版本、各个 tarball URL 和哈希。
- 补丁和包 override 也属于包定义，应放在 `pkgs/`；Legion 使用带点阵字体补丁的 `pkgs.swayimg-legion`，Mech/TB321FU 使用通用 `pkgs.swayimg`。两者版本跟随 nixpkgs pin，升级后要确认补丁仍适用。

## 常规流程

```sh
nrs update          # npins update + 更新 pkgs/updatable.txt 中的本地包 + 求值
nrs check           # 只求值，不构建
nrs plan            # 构建并预览 switch 会启停/重启哪些服务
nrs build           # 构建启动文件
nrs verify          # 在当前系统上做装机后自检
```

涉及内核、initrd、dinit、turnstile、elogind 或核心服务时：

```sh
nrs boot
sudo reboot
```

重启后复查 `/proc/1/comm`、`dinit-health`、`nrs list` 和关键服务。完整原子性说明见 [atomic-updates.md](./atomic-updates.md)。

新安装的启动项 generation 会跟随 NixOS system profile 的世代号；旧的 `nrs` 独立编号条目会在保留窗口内继续存在，按安装顺序逐步退出。

## 本地包更新

```sh
nrs update
nrs bump helium
nrs bump zen-browser
```

`nrs bump` 只处理 `pkgs/updatable.txt` 里的包；本地包目录可以用 `nix-update.args` 提供额外参数。`nix-update.args` 中出现多个 `--system` 时，`nrs bump` 会逐个系统执行，以更新各架构的哈希。只修改包声明、安装声明的文件位于 `config/apps/` 或 `hosts/`，它们本身不参与 nix-update。

## 升级 Dinit/框架时检查

1. `nrs check` 通过，三台主机都能求值。
2. `nrs build` 通过，生成的 `/etc/dinit.d` 能通过 `dinit-check`。
3. `dinit-health`、`dinit-health-watchdog` 和用户会话健康检查在重启后能运行。
4. 服务依赖没有循环；新增 `depends-on`/`before`/`after` 没有遗漏目标。
5. cgroup v2 限制（memory/pids/cpu/io）在重启后仍能应用。
6. 旧的辅助服务名、profile patch 和已删除服务引用要同步清理。

框架测试：

```sh
cd system/framework
for t in dinit dinit-udev dinit-desktop dinit-user boot dhcpcd firewall multi-node; do
  nix-instantiate tests -A "$t"
done
```

QEMU 测试需要 KVM。CI 的 `qemu-tests` 默认跳过；在仓库变量设置 `RUN_QEMU_TESTS=true`，并注册带 `self-hosted`、`linux`、`kvm` 标签的 runner 后运行：

```sh
cd system/framework
for t in dinit dinit-udev dinit-desktop dinit-user boot dhcpcd firewall multi-node; do
  nix-build tests -A "$t" --no-out-link
done
```

## 架构相关

- TB321FU 是 aarch64 主机；在 x86_64 上可以求值，但构建其 `bootFiles` 需要 aarch64 builder 或 qemu-user。
- TB321FU 内核升级：先在 x86_64 构建机运行 `tb321fu-nixos/tools/update-prebuilt-kernel.sh` 刷新 `prebuilt/kernel`（内核 `out` 与 `modules`），提交后更新本仓库的 `tb321fu` pin。平板执行 `git pull` 后直接 `nrs switch`；`nrs` 会在构建前自动导入新 pin 的 `file://` substituter，无需手动导入 modules。
- `nrs update` 后如果补丁因上游改动无法应用，需要更新 `pkgs/` 中的补丁或 override；这属于构建问题，不应通过跳过构建来绕过。

## 已知上游边界

- turnstile 没有 cgroup 委托接口；用户会话 cgroup 由 PAM/会话机制处理，无法完全原生映射。
- 没有 bootloader 级 boot counting；只有用户态健康门槛回退。
- `systemd-coredump` 和 `nvidia-persistenced` 尚未移植为 dinit 服务；需要时补原生模块并做 QEMU/真机验证。
- LUKS/LVM/ZFS 的 initrd 支持未实现；当前 initrd 覆盖常用简单文件系统，复杂根需要额外 stage-1 脚本。
