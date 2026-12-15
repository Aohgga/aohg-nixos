# 与 GitHub `origin/main` 的差异

基准：`1cd4f30 docs: 同步当前 nrs generation 为 59`（本轮推送前的 `origin/main`）。

本轮改动主要包括以下几块。

## 本地包与用户配置

- 删除 `dinit/config/system/core/packages.nix` 的 `_module.args` 包集合，把本地包统一改为
  在 `dinit/profiles/system.nix` 应用 overlay；应用模块改用 `pkgs.*`，不再注入
  `aohgPkgs`、`kittyWrapper`、`luciolePkg`、`mihomoPkg`、`steamPkg` 等参数。
- 新增本地包 `dinit/pkgs/kitty-wrapper`（原 `kittyWrapper` 实现）。
- 新增 `aohg.secretsPath` 选项集中提供 agenix 密文目录；security、Legion、Mech 改用该选项。
- 主用户名改为从 `config.aohg.user.name` 读取，移除用户、polkit、greeter、持久化、
  Jellyfin、主题和会话等处的硬编码 `aohg`；`/etc/issue` 去掉用户名。
- `pkgs/opencode-i18n-v2` 去掉空 `buildPhase`；`pkgs/dsh` 修正
  `nixkits-sudo-exec.js` 的可执行权限。

## 持久化与 Trash

- `impermanence.nix` 改在 stage2 预激活阶段创建持久化源目录、目标父目录和文件，并按
  用户、组和模式设置属主/权限，不再由 tmpfiles 生成持久化规则；删除未使用的
  `aohg.persistence.system.files` 选项。
- 持久化 bind mount 统一带 `x-gvfs-hide`、`x-gvfs-trash`；initrd 的 bind 挂载改为
  `mount -o` 保留选项，并将 `/run/mount/utab` 的 `/newroot` 路径修正后带入新根，
  修复 GLib/GIO Trash 和 Trash portal。
- 清理 users、cron 中与框架/持久化重复的 tmpfiles 规则；Mech 持久化整个 `.var`，
  移除 VirtualBox 的 `.var` 属主补丁；home-activate 创建 `.var` 并对路径做 shell 转义。

## 启动优化

- `local-fs` 等待块设备时，已挂载的挂载点不再等待缺失设备。
- `plymouth-quit` 缩短等待时间，最后用 `pkill -9` 兜底，减少启动尾部等待。

## dinit 服务与脚本

- dsh-web 的 `waits-for` 增加 NetworkManager、mihomo（若启用）。
- xdg-data-dirs 改为安全链接逻辑，不再无条件 `rm -rf` 非链接目录，并使用 coreutils
  绝对路径和 shell 转义。
- Jellyfin 服务的目录选项类型由 `types.path` 改为 `types.str`。
- nrs 找不到对应主机 profile 时直接报错退出，不再回退 Legion；usage 列宽动态计算，
  fish 补全读取 `$REPO/pkgs/updatable.txt`。
- 移除 `dinit.legacy`、`dinit.ttys`、`dinit.failOnLegacyServices` 兼容选项及相关断言、
  生成逻辑；框架测试改用真实的 `dinit.services`。

## CI、样式与主机

- CI 对 `dinit/scripts/*.in` 执行 `bash -n`，并新增 shellcheck 检查 dinit 脚本、主题脚本
  和 `nrs.sh.in`。
- 清理若干文件的缩进、空行和过时注释，无逻辑变化。
- Mech 混合模式下 umbriel 通过 `[drm] ignored_pci_addresses = ["0000:00:02.0"]`
  忽略 Intel 核显，只使用 NVIDIA；接在 Intel 上的 `eDP-1` 此时不会由 umbriel 驱动。

## 验证

- `nix-instantiate default.nix`：Mech、Legion 的 toplevel 均通过。
- `nix-instantiate profiles/system.nix`：Mech、Legion 的 console profile 均通过。
- `dinit/framework` 的 `dinit`、`dinit-udev`、`dinit-desktop`、`dinit-user`、`boot`、
  `dhcpcd`、`firewall`、`multi-node` 测试均可求值。
- 未执行完整整机 `nix build`、QEMU 测试或真机重启验证。
