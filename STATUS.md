# 状态

最后更新：2026-12-15。

## 结构

仓库由两套自包含、都可以日常使用的配置树组成：

- `systemd/`：从 5883723（dinit 迁移前最后一个 systemd 版提交）恢复的配置树，可日用；
  home 配置已并入 `nixos/`（`hjem.users.<user>.*`）。保留作另一套完整实现和回退。
- `dinit/`：dinit 版（PID 1 是 dinit），可日用；当前 Mech 运行这套（nrs generation 54）。
  dinit 树按 `framework/`、`local/`、`config/`、`hosts/`、`pkgs/` 等目录组织。

持久化由各自的应用/系统模块用 `aohg.persistence.*` 登记：应用模块登记自己的目录，
主机模块只放主机级系统路径和 home 根等主机设置；dinit 主机级配置位于
`dinit/hosts/<Host>/config/system/persistence.nix`。

## 验证

- `dinit/`：四套 profile（Mech/Legion 的 dsh/console）断言通过；框架的
  `dinit` / `dinit-udev` / `dinit-desktop` / `dinit-user` / `boot` / `dhcpcd` /
  `firewall` / `multi-node` 八个测试可求值。
- 当前 Mech 运行 generation 54；系统与用户健康检查为 `summary: PASS`，
  用户 manager 位于 logind session 的 cgroup `/2`。
- `dinitCheck`、`dinitServices`、cgroup setup、stage2、用户服务和 nrs 可构建；
  `nrs-boot-confirm` 已随启动物料安装，等待下一次 nrs 安装后做实际回退验证。
- `systemd/`：此前的记录是 `nix-instantiate` 求值 Legion 和 Mech 都通过
  （Legion `f3lwihi0…`、Mech `7haa3bgm…`，nixpkgs `f13cc22`）。
- `.tack/pins.lock.json` 的 millennium pin 固定到 `3b3702aa`：上游在 rev `38953e2`
  删除了 `packages/nix/flake.nix`，不修的话 Legion 求值会失败。
- 没有跑完整 QEMU 测试；CI 已加入可选的 KVM 自托管 job，runner 仍需注册。

## 待办

1. 下一次从当前 dinit 系统执行 `nrs boot`/`nrs switch` 后，确认
   `boot-pending` 写入与启动确认/回退流程。
2. 注册带 `self-hosted,linux,kvm` 标签的 runner 后运行 QEMU 测试。
3. 继续清理 dinit 与 systemd 两棵树在文档和构建验证上的残留差异；
   两棵树不互相复制。
