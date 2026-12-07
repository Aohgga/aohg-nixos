# 状态

最后更新：2026-12-08。本文件只写"现在是什么状态"和"踩过的坑"。

## 一句话

本仓库现在是 **Legion / Mech 的 dinit 系统配置**（systemd 版已被覆盖，GitHub 有备份）。
Legion 的上一版已装机并验证通过；仓库在这之后又做了结构重排和若干清理，
**下一次 `nrs boot-uki` 才会生效**。Mech 从未真机启动过。

## 构建状态（已验证）

```
legion          w3w9s6zm…
legion-console  gy1xnnxk…
mech            c1d8drxw…
mech-console    5ybwsp79…
```

`environment.systemPackages` 161 个；`~/.config/noctalia/config.toml` 评估出 4019 字节，
基础段 + 13 个 `mkAfter` 模板都在。

## 结构变化（相对上一版已装系统）

- 根目录 `home/` 删除：用户配置并入 `nixos/desktop/`、`nixos/system/`（主题在
  `nixos/desktop/theme/theme.nix`，umbriel 在 `nixos/desktop/umbriel*.nix`）。
- 模块顶部多余的参数集删掉（`{ lib, ... }` → `{ ... }`，53 个文件）。
- `app2unit`、`qtengine-config.json` 删除；qtengine 配置内联进 theme 模块。
- 主题包（GTK/图标/光标/字体）合并进 `theme.nix`，不再单独成文件。
- `slurp` 删除（`gpu-screen-recorder` 的运行时依赖）。
- 模块参数表 `...,` 语法错误已修（36 个文件）。

## 验证状态

- 构建：四个产物全部通过（上面）。
- 运行时（上一版已装系统验证过）：noctalia/fcitx5/nrs 存在、`nvidia-drm.modeset=1`、
  `/run/opengl-driver`、pam_env 的 `LD_LIBRARY_PATH`/`LIBVA_DRIVER_NAME`、用户 dbus、
  gcr-ssh-agent socket、dinit-health 干净。
- 未验证：本轮的目录重排/主题合并/参数清理（需装机）、Mech 全部、btrfs-wipe、
  impermanence（Mech）、lact、virtualbox、flatpak、bootloader 菜单最终排序。

## 经验（踩过的坑）

1. **`_module.args` 不装包**：服务用 `mihomoPkg` 这类参数只是拿到绝对路径，
   CLI 不会进 PATH。删"应用条目"前要确认它真的被别的**已安装包**拉进来
   （`slurp` 之于 `gpu-screen-recorder` ✓，`mihomo` 之于代理服务 ✗）。
2. **内核参数必须从 `boot.kernelParams` 生成进 UKI cmdline**：以前硬编码，
   把 `nvidia-drm.modeset=1` 丢了，NVIDIA 完全不参与（PRIME/硬解全废）。
3. **图形会话变量要走 pam_env**：`environment.variables` 只对登录 shell 生效。
4. **dinit 的 `command` 不做 shell 解析**：`;`、重定向、展开要包 `writeShellScript`。
5. **initrd 里的 bind mount 要先建源目录**（tmpfiles 在 stage 2 才跑）。
6. **btrfs-wipe 在 initrd 挂 root 之前**：脚本里多行 `if` 要用子 shell 包起来。
7. **bootloader entry 按 NixOS builder 格式**：`title NixOS (Generation N …, built on D)`、
   `version` 裸数字、`options` 以 `init=` 开头、`machine-id`、`sort-key` 分组；
   prune 要同时删 classic 和 UKI 两种 entry。
8. **Nix 参数表里 `...` 必须最后且不带逗号**。
9. **`/boot` 是 `fmask=0077`**：普通用户（含 fish 通配符）读不了目录，命令要放
   `sudo sh -c '...'` 里。
10. **依赖判断**：只有"被已安装包拉进来"的才算依赖；服务/模块引用的不算。

## 未完成

1. Mech 真机首启（没有硬件）。
2. 本轮结构重排的装机验证（Legion）。
3. virtualbox 高级选项（`enableKvm`/`addNetworkInterface`/hardening）未移植。
4. nix-flatpak 声明式管理未移植（只装 CLI）。
5. 真机验证：nvtop iGPU、mpv、关机清屏、btrfs-wipe、impermanence、lact、virtualbox。
