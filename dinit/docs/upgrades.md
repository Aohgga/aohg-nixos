# 升级与回归流程

## 当前基线

- Dinit: 0.23.0（支持 cgroups、utmp、supplementary-groups、capabilities、
  io-priority、oom-score-adjust）。
- turnstile: 0.1.11。
- 依赖 pin 在仓库根的 `.tack/pins.toml`，本地包清单在 `pkgs/updatable.txt`。

## 常规升级

```sh
nrs update        # tack update + 本地包更新 + 求值检查
nrs check         # 只求值，不构建
nrs plan          # 构建并预览 switch 的服务变更（不激活）
nrs build         # 构建 bootFiles，留下 result / result-sys
nrs verify        # 在当前系统上自检
```

`nrs switch` 在 activation、cgroup 同步和 `dinit-health` 通过后才提交 loader
默认项；涉及 Dinit、turnstile、elogind、内核或 initrd 的升级，用
`nrs boot` 安装新 generation 后重启验证。

`dinit-health` 是一次性启动门槛；`dinit-health-watchdog` 默认每 300 秒复查并把
失败集合变化写入 `/var/log/dinit/health-events.log`。用户会话侧的
`dinit-health` 同样周期复查，失败集合变化时通过桌面通知提示。

## 升级 Dinit/服务框架时重点检查

1. `nrs check` 和 Mech/Legion 的配置断言通过。
2. `nrs build` 通过，生成的 `/etc/dinit.d` 能通过 `dinit-check`。
3. `dinit-health-watchdog`、用户 dinit-health、`dinit-health` 服务本身
   在重启后能运行。
4. 所有 dinit 服务的 `depends-on`、`before`、`after` 没有循环；新增警告
   要看 `nrs build` 的断言输出。
5. cgroup v2 限制（特别是 memory/pids/cpu/io）在重启后仍能应用。
6. 旧 dinit 服务文件或 profile patch 中引用已删除服务名时要同步清理。

## QEMU 测试

框架的 QEMU 测试需要 KVM。CI 的 `qemu-tests` 任务默认跳过；在仓库变量
设置 `RUN_QEMU_TESTS=true`，并注册带 `self-hosted`, `linux`, `kvm` 标签的
runner 后会运行：

```sh
cd dinit/modules/framework
for t in dinit dinit-udev dinit-desktop dinit-user boot dhcpcd firewall multi-node; do
  nix-build tests -A "$t" --no-out-link
done
```

## 已知上游边界

- `turnstile` 没有 cgroup 委托接口；当前用户 manager 的 session cgroup
  映射由 PAM 钩子完成，无法完全原生化。
- 没有 bootloader 级 boot counting。当前只有用户态健康门槛回退：
  `nrs-boot-confirm` 在启动后 120 秒复查 `dinit-health`，失败时改回上一个 loader
  默认项；内核/initrd/dinit 在用户态之前失败时无法覆盖，仍需真机/引导层验证。
- 不使用的 `dinit.legacy.services` 在 host 配置中设为 build error；
  新增 NixOS 服务模块时应直接写原生 dinit 服务，不要留 inert 定义。
- `systemd-coredump` 与 `nvidia-persistenced` 尚未移植为 dinit 服务；
  需要时单独补原生模块并加 QEMU 验证，不影响现有主机。
