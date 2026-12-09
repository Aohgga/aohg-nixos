# 状态

最后更新：2026-12-09。

## 结构

仓库已拆成两套自包含配置树：

- `systemd/`：从 5883723（dinit 迁移前最后一个 systemd 版提交）恢复的完整配置树，日常使用。
- `dinit/`：**实验性** dinit 版，内容来自拆分前的 HEAD，只作实验保留。

本次拆分只移动和恢复文件，**没有跑 Nix 求值或构建**。两套树能否继续构建、
`dinit/` 的装机配置是否与移动前完全一致，都还没有验证。

## 待办

1. 分别在 `systemd/` 和 `dinit/` 内求值/构建，确认两套都能出 toplevel。
2. `.github/workflows/check.yml` 仍引用根 `default.nix` 和 `./.tack`，拆分后会失败；
   需要改成两套分别 eval，或从仓库根移除 CI。
3. 本次重构尚未提交，`git status` 里可见 rename 和新增的 `systemd/`。
4. dinit 版的构建与装机仍按 `dinit/README.md` 执行（`cd dinit` 后 `nrs boot`）。
