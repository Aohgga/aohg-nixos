# 状态

最后更新：2026-12-13。

## 结构

仓库已拆成两套自包含、都可以日常使用的配置树：

- `systemd/`：从 5883723（dinit 迁移前最后一个 systemd 版提交）恢复的配置树，可日用；
  home 配置已并入 `nixos/`（`hjem.users.<user>.*`）。保留作另一套完整实现和回退。
- `dinit/`：dinit 版（PID 1 是 dinit），可日用；当前 Mech 就运行这套（nrs 第 37 代）。

持久化由各自的应用/系统模块用 `aohg.persistence.*` 登记：应用模块登记自己的目录，
host 的 `nixos/system/persistence.nix` 只放主机级系统路径和 home 根等主机设置。

## 验证

- `dinit/`：`nix-instantiate` 求值 Legion 和 Mech 都通过；框架的
  `dinit` / `dinit-udev` / `dinit-desktop` / `dinit-user` 四个测试也能求值。
  当前 Mech 运行态 `/proc/1/comm` = `dinit`，`scripts/check.sh` 通过，
  `/run/dinit-health.log` 为 `summary: PASS`。
- `systemd/`：此前的记录是 `nix-instantiate` 求值 Legion 和 Mech 都通过
  （Legion `f3lwihi0…`、Mech `7haa3bgm…`，nixpkgs `f13cc22`）。
- `.tack/pins.lock.json` 的 millennium pin 固定到 `3b3702aa`：上游在 rev `38953e2`
  删除了 `packages/nix/flake.nix`，不修的话 Legion 求值会失败。其他 pin 保持当时
  构建用的版本。
- 没有跑完整 `nix build`（只求值到 toplevel derivation），QEMU 测试也未实际启动。

## 待办

1. `dinit/` 的完整 `nix build` 和 QEMU 测试仍未跑；框架测试目前只保证能求值。
2. CI 已改为分别求值两棵树，并检查 dinit 框架测试求值和 shell 脚本语法；
   首次运行需要在 GitHub 上确认。
3. dinit 树还有未提交改动（本次修改先不提交，见 `git status`）。
4. 两套配置的构建与装机分别按各自 README 执行（dinit 是 `cd dinit` 后 `nrs boot`）。
