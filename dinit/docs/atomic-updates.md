# 原子更新

## 结论

完整原子性的事务边界是**一次启动**，不是 `nrs switch`。

- 要原子更新：`nrs boot`，然后 `sudo reboot`。
- `nrs switch` 是**尽力而为的热切换**，不是原子操作。只适合没有内核/initrd/PID 1 变化、
  且能接受部分服务不重启的小改动。

## 现在是原子的部分

- **构建**：Nix store 路径不可变；只有构建成功后才会得到新的 toplevel，失败不会产生半成品。
- **启动产物**：每一代在 `/boot/dinit/gen-N` 下有自己的内核/initrd/UKI；旧 generation 保留。
- **`/etc/static`**：`setup-etc.sh` 用 `ln -sfn` 原子地把 `/etc/static` 指向新配置的 etc 树；
  绝大多数 `/etc` 文件是指向 `/etc/static/...` 的符号链接，因此会整体切换。
- **`/run/current-system`**：指向新 toplevel 的符号链接切换是原子的。
- **启动边界**：成功安装 boot entry 并重启后，kernel、initrd、PID 1、`/etc`、
  system profile 全部来自同一个 generation，不会出现“新内核 + 旧用户态”或反之。
  注意 boot 安装脚本本身不是跨文件事务；如果复制过程中断电，按 loader 当前默认项或
  上一代回退。

## 现在不是原子的部分

- **PID 1 不能替换**：dinit 正在运行，`nrs switch` 不会 exec 新的 init。
- **服务重启是逐个进行的**：`nrs switch` 对变更服务逐个 `dinitctl reload` / `restart`；
  没有跨服务事务。`dbusd`、`elogind`、`polkitd`、`turnstiled`、`greetd`、`udevd`、
  `NetworkManager` 等核心服务被保护，不会热重启。
- **启动项安装先于 activation**：当前 `nrs switch` 会先安装新 boot entry，再执行
  `activate`；如果 activation 失败，loader 默认项可能已经指向新 generation，但当前运行
  的系统仍是旧的。下次启动会进入新系统，而不是自动回到旧系统。
- **没有 cgroup 事务**：不能把一组服务当作一个整体冻结、切换、失败回滚。
- **用户会话不会热迁移**：合成器、登录会话和已打开的应用继续使用旧 closure；需要
  重新登录或重启。

## 推荐的原子更新流程

```sh
# 1. 构建并安装为下一次启动项；不立即 activate
nrs boot

# 2. 重启，让 kernel/initrd/PID 1/用户态一起切换
sudo reboot
```

重启后：

```sh
cat /proc/1/comm              # 应该是 dinit
dinit-health                  # 关键服务
nrs list                      # 当前 generation / loader 默认项
```

如果新系统起不来或关键服务失败，在 systemd-boot 菜单选择上一代（或启动后
`nrs rollback`），不要试图在启动失败的系统里热修复。

## `nrs switch` 的定位

`nrs switch` 允许不重启就更新一部分用户态和普通服务，但它的保证是：

- 构建成功；
- `/etc/static` 和 `/run/current-system` 指向新配置；
- 未受保护的服务尽量 reload/restart；
- 内核/initrd 和受保护服务保持旧状态，等下次重启。

它**不保证**：

- 新旧用户态不会同时存在；
- 所有服务同时切换；
- activation 失败会自动回滚；
- 新 boot entry 会自动回退。

因此，涉及内核、initrd、dinit 本身、glibc、dbus/elogind/greetd/NetworkManager 的更新，
一律使用 `nrs boot` + 重启。

## 如果要更强的原子性

按收益排序，后续可以这样做：

1. **两阶段 switch**
   先安装 boot files 但不改 loader 默认项；`activate` 成功后做健康检查，再原子地提交
   loader 默认项；失败则把 `/etc/static`、`/run/current-system` 和已重启服务回滚。
   这能消除“activation 失败但启动项已切换”的窗口，但仍不能替换 PID 1。

2. **启动成功确认 / boot counting**
   给新 entry 加启动计数，首次启动后由健康检查确认；连续失败时自动隐藏新 entry 或切回
   上一代。需要改 bootloader 条目格式，并定义“启动成功”的判定。

3. **kexec 切换内核**
   能在不经过固件菜单的情况下进入新内核，减少一次完整固件启动；但 initrd、PID 1 和
   用户态仍然要重新初始化，不等于热切换。

4. **服务事务组**
   把强相关服务（例如 NetworkManager + 依赖它的服务）定义成可整体停止/启动的组，
   配合 cgroup 或 dinit 的依赖图做组级切换；这只能缩小混合窗口，不能做到 PID 1 级原子。

## 不要做的事

- 不要把 `nrs switch` 描述成原子更新。
- 不要在 `switch` 里热重启 dbus/elogind/greetd/NetworkManager 这类核心服务。
- 不要在没有健康检查和回滚路径时自动确认新 boot entry。
