# 原子更新

## 结论

完整的原子性边界是**一次启动**，不是 `nrs switch`。

- 要整套更换内核、initrd、PID 1 和用户态：使用 `nrs boot`，然后重启。
- `nrs switch` 是尽力而为的热切换，适合没有内核/initrd/PID 1 变化、且能接受部分服务不重启的小改动。

## 已经保证的部分

- **构建**：Nix store 路径不可变；只有构建成功才得到新的 toplevel。
- **启动产物**：每一代 boot entry 有自己的内核、initrd 和生成的系统文件；新启动项的 generation 使用 NixOS system profile 的世代号，旧 `nrs` 独立编号条目按安装顺序保留，随后退出保留窗口。
- **系统配置树**：`/etc/static` 和 `/run/current-system` 通过符号链接切换。
- **用户 dinit 服务重载**：`nrs switch` 在切换系统后对所有活跃用户实例执行已加载服务定义的 `reload`，并自动重启 Noctalia；`nrs build`/`nrs boot` 不做这件事。dinit 只更新服务定义，不重启已运行的用户进程。
- **启动项提交**：`nrs switch` 先安装新的 boot entry，但只有在 activation、cgroup 同步和 `dinit-health` 通过后才提交 loader 默认项。失败时默认项仍指向旧 generation；`NRS_SKIP_HEALTH=1` 可跳过健康检查。
- **用户态确认**：`nrs boot` 和 `nrs switch` 会记录上一个 loader 默认项；新 generation 启动后，`nrs-boot-confirm` 在 120 秒后复查健康，失败时把 loader 默认项指回上一代。这是用户态健康门槛，不是 bootloader 级 boot counting。
- **启动边界**：成功安装启动项并重启后，内核、initrd、PID 1 和用户态来自同一个 generation。

## 不保证的部分

- **PID 1 不替换**：dinit 正在运行，`nrs switch` 不会 exec 新的 init。
- **逐个服务重启**：变更服务按依赖逐个 reload/restart，没有跨服务事务。
- **核心服务不热重启**：dbusd、elogind、polkitd、turnstiled、greetd、udevd、NetworkManager 等保持运行。
- **不自动回滚已激活的用户态**：activation 可能已经改写 `/etc` 和 `/run/current-system`；失败时只是阻止下次启动自动进入新 generation。
- **不覆盖早期启动失败**：如果内核、initrd 或 dinit 自身在用户态健康检查前失败，健康门槛无法自动回退，需要在 systemd-boot 菜单选择上一代。
- **没有 cgroup 事务**：不能把一组服务当整体冻结、切换、失败回滚。
- **用户会话不热迁移**：除 Noctalia 外，已运行的用户服务、合成器和已打开的应用继续使用旧 closure；需要重启对应服务、重新登录或重启。

## 推荐的更新流程

### 完整切换

```sh
nrs boot
sudo reboot
```

重启后确认：

```sh
cat /proc/1/comm       # dinit
dinit-health
nrs list
```

如果新系统无法启动或关键服务失败，在 systemd-boot 菜单选择上一代；启动后也可以 `nrs rollback`。

### 热切换

```sh
nrs plan              # 预览将变化/重启的服务
nrs switch            # 立即 activate；非原子
```

`nrs switch` 适合不涉及内核、initrd、dinit、glibc 和核心服务的普通配置变更。涉及这些组件时一律使用 `nrs boot` + 重启。

## 更强的原子性（后续方向）

1. **两阶段 switch**：提交 loader 默认项前完成健康检查；失败时回滚 activation 副作用。当前已有健康门槛，但没有完整的 activation 回滚。
2. **boot counting**：bootloader 级启动计数，连续失败自动隐藏新 entry 或切回上一代。
3. **kexec**：减少固件启动耗时，但仍需重新初始化 initrd、PID 1 和用户态，不等于热切换。
4. **服务事务组**：对强关联服务做组级停止/启动，只能缩小混合窗口。

## 禁止事项

- 不要把 `nrs switch` 当作原子更新。
- 不要在 `switch` 中热重启 dbus、elogind、greetd、NetworkManager 等核心服务。
- 不要在缺少健康检查和回退路径的情况下自动确认新 boot entry。
