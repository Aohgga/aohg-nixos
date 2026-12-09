# 状态

最后更新：2026-12-09。

## 结构

仓库已拆成两套自包含配置树：

- `systemd/`：从 5883723（dinit 迁移前最后一个 systemd 版提交）恢复的配置树，日常使用。
  home 配置已并入 `nixos/`：用户文件写 `hjem.users.<user>.*`，不再有单独的 `home/`
  目录。
- `dinit/`：**实验性** dinit 版，内容来自拆分前的 HEAD，只作实验保留。

## 验证

- `systemd/`：`nix-instantiate` 求值 Legion 和 Mech 都通过（Legion `f3lwihi0…`、
  Mech `7haa3bgm…`，nixpkgs 用今天构建系统时的 `f13cc22`）。
- `.tack/pins.lock.json` 的 millennium pin 固定到 `3b3702aa`：上游在 rev `38953e2`
  删除了 `packages/nix/flake.nix`，不修的话 Legion 求值会失败。其他 pin 保持今天
  构建用的版本。
- `dinit/`：没有跑完整求值，只对改动文件做了语法解析。
- 没有跑完整 `nix build`（只求值到 toplevel derivation）。

## 待办

1. `dinit/` 的完整求值/构建还没跑。
2. `.github/workflows/check.yml` 仍引用根 `default.nix` 和 `./.tack`，拆分后会失败；
   需要改成两套分别 eval，或从仓库根移除 CI。
3. 本次重构尚未提交，`git status` 里可见 rename、新增和删除。
4. dinit 版的构建与装机仍按 `dinit/README.md` 执行（`cd dinit` 后 `nrs boot`）。
