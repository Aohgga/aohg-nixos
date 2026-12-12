# 与 GitHub `origin/main` 的差异

基准：`e7c07b3 systemd：home 配置并入 nixos，修 millennium pin`。

这份提交把工作区里此前未提交的改动一起纳入，主要包括以下几块。

## dinit 框架

- 删除 41 个未使用、且只有 `dinit.legacy.services.*`（inert）定义的服务模块：
  acpid、atd、autologin、avahi、blocky、ddccontrol、docker、dropbear、earlyoom、
  fcron、forgejo-runner、fprintd、fwupd、illum、incus、iwd、jellyfin、keyd、
  lemurs、ly、mariadb、nvidia-persistenced、nvidia-powerd、nzbget、ollama、
  php-fpm、postgresql、radarr、ratbagd、rsyslog、sddm、sonarr、sshguard、
  system76-scheduler、thermald、tlp、uptime-kuma、vector、victorialogs、vnstat、
  zerotierone。
- 保留的服务模块不再生成 inert legacy 服务：实际服务由
  `modules/framework/modules/dinit/services.nix` 提供（dbusd、polkitd、seatd、
  greetd、rtkit-daemon、udevd、accounts-daemon、mdevd），dhcpcd 迁移为原生
  `dinit.services.dhcpcd`，nftables 使用 `dinit.tasks.nftables`，
  sessiond-power/uaccess 只保留 options。
- 删除 `tests/finit` 旧测试；测试库、dinit-desktop/udev/user 测试对齐当前服务名。
- 更新 `DINIT.md`、`VERIFY.md`、`COMPARISON.md` 与模块测试说明。

## dinit 应用与系统

- 删除 **appimage-manager**：应用模块、主题配色模板、`.tack` input、
  `core/packages.nix` 里的包定义。
- 删除 **nix-ld**：`nixos/system/core/nix-ld.nix`、`nixos/default.nix` 的 import、
  `tools.nix` 的包、Legion stage 2 的 `/lib64` 链接。
- 新增本地包：
  - `pkgs/elyterminal`：ELYTerminal 0.2.9 官方 `tar.gz`，autoPatchelf + wrapper。
  - `pkgs/elyoffice`：ElyOffice 0.1.21 官方 Arch `.pkg.tar.zst`，放进
    `buildFHSEnv`，补 `krb5`、`libxml2`、`libxslt`、`curl`、`lcms2`、`nss`、
    `nspr`、`pixman`、`librdf_*`、`cups`、`zenity` 等库；不再使用 AppImage 或
    nix-ld。
- 新增 `nixos/apps/System/elyterminal.nix`、`nixos/apps/Office/elyoffice.nix`，
  并登记持久化目录。
- musicfox 增加 cookie wrapper：从 `/run/agenix/musicfox-cookie` 读
  `MUSICFOX_COOKIE`，再执行本地 `aohgPkgs.go-musicfox`。
- 修复 `home-activate` 只 chown 直接父目录、导致 `~/.local/share` 和
  `~/.local/state` 归 root 的问题；增加 home 文件与持久化 bind 的冲突断言。
- 其他修复：tmpfiles/持久化去重、framework `.tack` 随 `nrs update` 更新、
  `nrs` fish 补全路径、`SSH_AUTH_SOCK` 使用 uid、console profile 关闭
  `dinit-health`、`protect-gen38.sh` 参数化、`update-notify` 去掉硬编码代理和
  路径、删除 `appimage-fhs-rootfs.nix` 孤儿、清理无用 `aohgPkgs` let。

## dinit 文档、CI 与主机配置

- `dinit/AGENTS.md` 按当前 `nixos/ + modules/local/ + hosts/` 结构、
  `aohg.home`、`dinit.tasks/services` 重写。
- 根 `README.md`/`STATUS.md` 与 dinit 的 README/STATUS 改为“两套配置都可日用，
  当前 Mech 运行 dinit”；持久化描述改为由各应用/系统模块自行登记。
- 修正 `VERIFY.md`、`COMPARISON.md`、迁移文档、`chimera-comparison.md` 的旧路径、
  47→60 个服务、hjem/aohg.home 等过时内容。
- CI 改为分别对 `dinit/` 和 `systemd/` 求值，检查 shell 语法，并对 dinit framework
  测试做求值；不再引用根目录不存在的 `default.nix`/`.tack`。
- 主机配置：Mech 的 i915/initrd Plymouth、2560x1440 UKI splash、nofile rlimit、
  nvidia 早期加载；Legion 的 ntsync 去重；两个 console profile 的 health。
- `.tack/pins.lock.json` 与 `.tack/pins.toml` 的既有/本轮 pin 调整（移除
  appimage-manager input）。

## systemd 树

- 纳入工作区里已有的 `systemd/nixos/system/boot/boot.nix` 和新增的
  `systemd/scripts/install-uki.sh`。两棵树的正式同步不在本次范围内。

## 验证

- `nix-instantiate`：
  - Legion `2isrv9m3v00xjyjx8011jgdb53liq0ki`
  - Mech `h2x6vgk4bvm1hy5ip26a89sngshsswba`
- 本地包构建：
  - `elyterminal-0.2.9` → `/nix/store/bnsa17sax740z8ncmq6j3iklj6ab9zfj`
  - `elyoffice-0.1.21` → `/nix/store/wibl2fyjpizcqmh70csnb6zvhswjhw22`
- `elyoffice ely-table --help` 实际启动成功并输出 usage；ElyDoc 的 LOK worker
  不再报 `libgssapi_krb5.so.2` 缺失。
- framework 测试 `dinit`、`dinit-udev`、`dinit-desktop`、`dinit-user`、`boot`、
  `dhcpcd`、`firewall`、`multi-node` 均可求值。
- 没有运行 QEMU 测试，也没有完整 `nix build` 整机 toplevel。

## 已知边界

- UKI `.splash` 仍嵌在 UKI 里；Mech 当前通过 `i915` + initrd Plymouth 尽快接管
  画面，因此 UKI 静态图只出现很短，随后是 Plymouth（这是 `boot.nix` 的现有行为）。
- `systemd/` 树仍保留自己的 appimage-manager/nix-ld 配置；本次只清理了 dinit 树。
- 旧 AppImage 文件、appimage-manager 用户数据已在工作区外删除；其旧 bind mount
  目录在重启后可 `rmdir` 清理。
