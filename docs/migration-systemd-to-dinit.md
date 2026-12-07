# systemd → dinit 迁移对比

把整个仓库从 systemd 版本迁移到 dinit 版本。下面按"原 systemd 版本 → 现在"对比。

## init 与运行时
- 原：systemd 作为 PID 1，使用 NixOS 标准模块；journald / logind / resolved /
  timesyncd / systemd-udev 全部存在。
- 现：dinit 0.23 作为 PID 1（dinit 框架，位于
  framework/ 目录），仓库内不再包含 systemd 模块。
  - 无 journald → syslogd + /var/log 持久化；logind → elogind；resolved →
    resolvconf；timesyncd → chrony；systemd-udev → eudev 3.3.0；
    tmpfiles 仍用 systemd-tmpfiles；会话用 turnstile + seatd。
  - boot 服务共 47 个（/etc/dinit.d/boot.d）：dbusd、elogind、polkitd、turnstiled、
    udevd/udev-trigger/udev-settle、NetworkManager、bluetoothd、pipewire、
    wireplumber、chronyd、crond、syslogd、smartd、udisks2、upower、
    accounts-daemon、power-profiles-daemon、rtkit、greetd、getty、hjem、
    nix-daemon、nix-store-perms、agenix、mihomo、jellyfin、dsh-web、scx-loader、
    ydotoold、zram、rcboot、boot-timing、dinit-health、drm-ready、plymouth 等。
  - home 侧仍是 hjem，但用户服务由 dinit 用户实例（turnstile）拉起：
    ssh-agent（gcr-ssh-agent）、mouselook、dbus。

## 构建与安装
- 原：lib.nixosSystem → nixosConfigurations.{Legion,Mech}；nixos-rebuild switch
  支持 live switch。
- 现：框架的 dinit 系统构建入口 → nixosConfigurations.{Legion,Mech}，另外暴露
  packages.x86_64-linux.{legion,legion-console,mech,mech-console}
  （UKI + bzImage + initrd + loader entry，由共享的 profiles/system.nix 生成）。
  - nrs 取代 nixos-rebuild：`switch`（默认）/ build / boot / boot-uki / list /
    rollback / generations / diff / check / verify / update / bump / gc / doctor /
    version；改动 = 构建 + 安装 /boot + 重启，`switch` 只是尽力而为的热切换，
    核心服务不热重启、内核/initrd 仍需重启。
    systemd 版的 `test`/`dry-activate` 在 dinit 下没有等价物，已去掉。
  - 安装入口：--arg profile ./hosts/<Host>/profiles/dsh.nix（或 console 变体）；
    nrs 默认按 `/proc/sys/kernel/hostname` 和 `NRS_VARIANT` 自动选 profile。

## 引导
- 原：systemd-boot，NixOS 默认 entry。
- 现：nrs 生成同样格式的 entry：title NixOS (Generation N dinit <os-release VERSION>,
  built on D)、version 为裸数字、options 以 init= 开头、machine-id、sort-key nixos-dinit；
  UKI 与 classic 二选一写入，prune 同时删除两种 entry 并保留最近 5 代；
  systemd 的旧 entry 保留作回退。
- UKI cmdline 由 boot.kernelParams 生成（nvidia-drm.modeset=1 等）；
  以前硬编码，参数会被静默丢掉（NVIDIA 完全不参与 PRIME/硬解）。
- splash：plymouth 两段式主题（黑底 + 220px NixOS 雪花，与 UKI .splash 对齐），
  boot-up / shutdown / reboot 三段共用；stage 2 启动、greetd 前带
  --retain-splash 退出；boottime 用 /run/boot 标记 + EFI LoaderTime*USec 统计。
- 关机 splash：`plymouth-shutdown` 不进 boot.d，而是 greetd 的硬依赖，dinit 关机时
  紧跟 greetd 停止；stop-command 先 `dmesg -n 1`，再 SIGKILL 持有 DRM 的合成器
  （避免优雅退出把 VT 切回 KD_TEXT、fbcon 重绘出文字），清空 VT 后启动
  `plymouthd --mode=shutdown`。dinit 的 shutdown helper 会 kill 掉所有进程再跑
  `/etc/dinit/shutdown-hook`，hook 在那里重新拉起 splash 直到 poweroff/reboot。

## 持久化
- 原：aohg.persistence（impermanence）+ btrfs-wipe（systemd initrd service）。
- 现：同样的 aohg.persistence.{system,home}.{directories,files} 选项，实现为共享
  模块的 bind mount（源 /persistent 或 /persist-home）；btrfs-wipe 移植到脚本化
  initrd，在挂 root 之前执行（多行命令用子 shell 包住）。
- Legion 改用共享模块（14 个系统路径 + 11 个 home 路径），agenix / ssh host key /
  nix-ld 仍在 stage 2；Mech 声明 root、home-root 两个 wipe 子卷及其目录列表。

## 图形 / 硬件
- nvidia legacy_580 + modeset（经 boot.kernelParams 传 nvidia-drm.modeset=1），
  Intel iHD 做 VA-API，Vulkan 走 dGPU 硬解（mpv hwdec=vulkan，已实机验证）。
- 图形会话变量改走 pam_env（LD_LIBRARY_PATH=/run/opengl-driver/lib、
  LIBVA_DRIVER_NAME=iHD、GTK/Qt 变量），systemd 的 sessionVariables 不再存在。
- virtualbox：修复框架 programs/virtualbox（kernelPackages.virtualbox 是函数，
  不能 .override），新增 enableExtensionPack；只在 Mech 启用。
- lact：新增框架 services/lact（lact daemon 作为 dinit 服务），只在 Mech 启用。
- reims-vgpu（Mech）：kvm 组 + /etc/vulkan/icd.d 链接；flatpak CLI；
  scx/tack/xrdb 等保留。

## 包与目录结构
- 原：nixos/apps/<大类>/ 只装包，home/<同类>/ 放 hjem 配置，两棵树一一对应。
- 现：两者合并进 nixos/apps/<大类>/<app>.nix（包 + hjem 配置同一文件）；
  根目录 home/ 删除，用户配置并入 nixos/desktop/、nixos/system/；
  主题（GTK/图标/光标/字体 + 用户级 noctalia 模板）集中在
  nixos/desktop/theme/theme.nix；umbriel 配置在 nixos/desktop/umbriel.nix +
  umbriel/*（import 顺序保持不变）；删除 app2unit、独立 qtengine-config.json
  （改为内联）、依赖项 slurp（gpu-screen-recorder 的运行时依赖）；
  清理模块顶部多余参数（53 个文件）；systemPackages 共 161 个。

## 文档 / 检查
- README 重写为 dinit 版本（构建、目录、约定、踩坑）；STATUS.md 记录状态、
  验证清单与经验教训；scripts/check.sh 做运行时体检
  （命令、cmdline/modeset、opengl-driver、pam_env、会话 socket、dinit-health）。

## 未验证
- Mech 真机首启（无硬件）、本轮结构重排的装机验证（Legion）、btrfs-wipe、
  impermanence、lact、virtualbox、flatpak 的实际使用。
