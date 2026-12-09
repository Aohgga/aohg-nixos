# AGENTS.md

本文件只管仓库根目录。两套配置的具体规则在各自的 AGENTS.md 里，改配置前先读对应那份。

## 结构

- 仓库根只放仓库级文件：`.github/`、`.dsh/`、`.gitignore`、README、STATUS 和本文件。
- `systemd/` 与 `dinit/` 是两套完整、自包含的配置树，互不引用。
- 不要在根目录添加 `default.nix`、`outputs.nix` 或 Nix 模块；构建和安装都在子树内进行。

## 修改规则

- 改 systemd 版：按 `systemd/AGENTS.md`。
- 改 dinit 版：按 `dinit/AGENTS.md`。
- 两棵树内容不共享：同名文件（README、AGENTS、secrets、`.tack`）各自维护。改动要明确
  针对哪一套，不要同步复制，除非需求就是两套同时改。
- 提交前确认改动只在目标子树内：`git diff` 的路径应带 `systemd/` 或 `dinit/` 前缀。

## 验证

```sh
cd systemd && nix build -f default.nix nixosConfigurations.Legion.config.system.build.toplevel
cd dinit   && nix-build  default.nix -A nixosConfigurations.Legion.config.system.build.toplevel
```

构建命令、注意事项和提交要求见各子树的 README/AGENTS。
