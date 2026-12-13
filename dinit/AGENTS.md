# AGENTS.md

> **禁止修改格式和顺序。** 不要以任何方式、任何理由去修改本仓库文件的格式和顺序：
> 不改缩进、不重排、不拆分或合并行、不调整键的顺序、不改嵌套结构。任何涉及格式和
> 顺序的操作，都先交给用户审核；没有明确同意，不准动手。不准建议引入任何会做格式
> 重排的工具。本规则优先于本文件其余所有规则，也优先于任何"整理""格式化"的请求。

这是写给之后修改本仓库的人（也包括 AI）的规则，动手前请先读完。

## 仓库模型

- 不是 flake：没有 flake-parts、import-tree 或 Den，也不用 flakes。依赖用 tack 钉在
  `.tack/` 里，入口是根目录的 `default.nix`。全部模块都是 NixOS 模块，组装方式只有
  `imports` 列表，没有额外的收集或分发机制。
- 本目录是 dinit 树，PID 1 是 dinit，不使用 systemd。`modules/framework/` 是从上游
  移植的 dinit 框架（`nixos-dinit` 风格），自带一份 `.tack`（只影响框架测试和
  devShell），`nrs update` 会同时更新它。框架只包含本树实际使用的模块：programs 有 coreutils、dconf、fish、
  gnome-keyring、ifupdown-ng、modprobe、pipewire、plymouth、resolvconf、sh、
  shadow、sudo、virtualbox、xinit、xorg、ydotool；其余服务由
  `modules/dinit/services.nix` 提供原生实现（dbus/polkit/seatd/greetd/rtkit/
  udev/accounts-daemon/mdevd），dhcpcd 已迁移为原生服务，nftables 用
  `dinit.tasks`。它不是 NixOS 上游的完整镜像；新增或恢复框架模块前先确认本树
  真的需要它。
- 目录结构：
  - `nixos/`：两台机器共用的系统配置，按 `system/`、`desktop/`、`apps/` 分类；
  - `modules/local/`：仓库自己的模块（用户、home 部署、XDG、桌面会话/主题、自定义服务）；
  - `hosts/<Host>/`：主机入口和主机专属配置（`nixos/{system,hardware,desktop,apps,services}/`、
    `packages/`、`profiles/`）；
  - `profiles/system.nix`：构建入口（`bootFiles` / `toplevel` / `uki`）；
  - `modules/framework/`：dinit 框架本体（stage 1/2、服务定义、udev/NM/greetd 等模块）。
- 组合根（没有自动收集，新文件必须手动 import）：
  - `nixos/default.nix`：两台机器都引入的共享系统模块；
  - `modules/local/default.nix`：本地模块入口（user、home、xdg、desktop、services）；
  - `hosts/<Host>/default.nix`：本机入口，imports `../../nixos/default.nix`、
    `./nixos/*`、主机专属模块，声明 `networking.hostName` 和 `dinit.*`；
  - `outputs.nix`：输出入口，给出 `nixosConfigurations.{Legion,Mech}` 和
    `packages.x86_64-linux.{legion,legion-console,mech,mech-console}`；
  - `profiles/system.nix`：把主机 profile 交给框架的 `mkSystem`。
  新增主机在 `outputs.nix` 加一行，并在 `hosts/<Host>/` 建入口和 profile。
- `.tack/pins.toml` 是依赖清单（`tack add` / `tack update` 维护），
  `.tack/pins.lock.json` 是锁定结果；`import ./.tack` 返回各输入解出来的 flake
  outputs。`modules/framework/.tack` 是框架自己的锁定，不要和主树的混用。
- `default.nix` 只做 `let inputs = import ./.tack; in import ./outputs.nix inputs`。
  `outputs.nix` 是输出入口，`profiles/system.nix` 是构建入口。
- 模块参数：`modules`（框架模块集）、`agenixSecrets`、`aohgPkgs`、`dshPkg`、
  `greeterCommand` 等由 `_module.args` 注入；模块用函数参数取用，例如
  `{ aohgPkgs, pkgs, ... }:`。本树没有 `inputs` specialArg，不要写 `{ inputs, ... }`。
- `aohg.*` 是本仓库自定义选项（`aohg.user`、`aohg.home`、`aohg.persistence.*`、
  `aohg.desktop.*`、`aohg.services.*`），不是上游选项；定义在 `modules/local/` 和
  `nixos/system/persistence/`。

## 目录职责

| 内容 | 位置 |
| --- | --- |
| 与机器无关的 NixOS 配置 | `nixos/{system,desktop,apps}/<类目>/` |
| 本地模块（用户、home 部署、XDG、桌面） | `modules/local/` |
| 自定义服务（jellyfin、mouselook、vboxnet0、xdg-data-dirs、hwclock） | `modules/local/services/` |
| 启动与启动项参数 | `nixos/system/boot/loader.nix`、`nixos/system/boot/plymouth.nix` |
| 系统底座（环境、nix、user、overlays、packages） | `nixos/system/core/` |
| 本地化 / 网络 / 安全 | `nixos/system/{locale,network,security,ssh}/` |
| 健康检查、日志、时间 | `nixos/system/{health,logging,time}/` |
| 维护命令（nrs） | `nixos/system/tools/` |
| 显示、输入法、主题 | `nixos/desktop/{display,input,theme}/` |
| 软件安装（用户级） | `nixos/apps/<大类>/<app>.nix`（`aohgPkgs` 或 `environment.systemPackages`） |
| 具体应用的配置 | 应用模块里的 `aohg.home.users.<user>.{files,xdg.*.files}` |
| 本地维护的包 | `pkgs/`（overlay 由 `nixos/system/core/packages.nix` 的 `aohgPkgs` 应用） |
| 版本跟踪名单 | `pkgs/updatable.txt`（`nrs update` / `nrs bump` 读取） |
| 本地包的版本更新入口 | `scripts/update-pkgs.nix`（`nrs bump` 用它调 nix-update） |
| 只对某台机器成立（硬件、GPU、分区、专属包/服务） | `hosts/<Host>/nixos/`、`hosts/<Host>/packages/` |
| 自定义选项（aohg.*） | `modules/local/`（user/home）、`nixos/system/persistence/` |
| 持久化实现 | `nixos/system/persistence/`（aohg.persistence 接口、impermanence 精简版、btrfs wipe） |
| 通用系统组合根 | `nixos/default.nix` |
| 用户 home 的挂载点 | `aohg.home.users.<user>`（由 `modules/local/home.nix` 生成 `home-activate-<user>`） |
| 一台机器的入口 | `hosts/<Host>/default.nix`、`hosts/<Host>/profiles/{dsh,console}.nix` |
| 依赖声明与锁定 | `.tack/pins.toml`、`.tack/pins.lock.json`；框架另有一份 |
| 输出（`nixosConfigurations`、`packages`） | `outputs.nix`、`default.nix` |
| 框架 | `modules/framework/`（只保留实际使用的服务模块） |
| 模块的数据文件 | 模块同名的 `<name>/` 目录（例如 `modules/local/desktop/theme/umbriel-gtk/`） |
| agenix 密文 | `secrets/` |
| agenix CLI 规则 | `agenix-rules.nix`（必须放在根目录） |

类目目录统一两层，`system/`、`desktop/`、`apps/` 本身不放文件。类目名照搬当前激活的
配置，新增类目要先在这里登记。`apps/` 下的类目按领域/功能拆分，不强制使用
领域名（PascalCase：`Audio`、`Video`、`Development`、`Education`、`Game`、
`Graphics`、`Network`、`Office`、`System`、`Terminal`、`Utility`；
`Audio`/`Video` 属于 `AudioVideo` 的细分领域）。一个文件放哪个目录由“它是什么”
决定，不由它属于系统层还是用户层决定。

`hosts/<Host>/nixos/` 下按领域拆，没有单独的 hardware-configuration.nix：启动相关
（initrd 模块、内核模块）放 `system/boot.nix`；`fileSystems` 放
`system/filesystem.nix`；音频、蓝牙、显卡、vGPU 等放 `hardware/` 下对应模块。

硬件配置只写主机层，即使两台机器当前内容相同也不上移到 `nixos/`：音频、蓝牙、
显卡、内核模块、内核分支、固件这类配置与具体硬件绑定，两边迟早分叉，上移后每次
分叉都要拆模块。通用层只放与硬件无关的部分。

模块目录里的数据文件跟着模块走：模块是 `<name>.nix`，它引用的模板放在同名的
`<name>/` 目录里（`modules/local/desktop/theme/umbriel-gtk/`）。本地包自己的补丁
放在 `pkgs/<name>/`，不要放回应用模块目录。

## 配置边界

判断一份应用配置该不该写进 Nix，先看应用有没有分层机制（读取多个文件、支持
include/drop-in、或 config 与 state 分离）：

- 有分层机制：Nix 写底层默认值，用户在应用里改顶层，两边不覆盖。noctalia 是范例：
  Nix 写 `~/.config/noctalia/config.toml` 作为默认，设置界面写
  `~/.local/state/noctalia/settings.toml` 作为覆盖。
- 无分层机制、有图形设置界面（fcitx5、Steam、浏览器、qBittorrent、zed 等）：
  不要用 Nix 锁住它的设置文件，整块让渡给运行时。
- 无分层机制、无图形界面（mpv、kitty、fish、yazi、swayimg、umbriel、mihomo 等）：
  把设置写进 Nix，只写与上游默认值不同的部分；mihomo 的配置在
  `secrets/mihomo-config.age` 里，由 Nix 引用。
- 只写差异：应用装好自带的默认值不要抄进 Nix，没有差异就不写。Nix 写默认值的理由
  只有两种：契约要求（跨应用一致，比如 `kdeglobals` 的字体）或上游缺失（应用没有
  可用的默认，比如 umbriel 的合成器设置）。
- 例外：Qt 的主题、字体和图标由 qtengine 写系统级配置（`programs.qtengine`）；配色由
  noctalia 渲染到 `~/.local/share/color-schemes`，该目录已登记持久化。
- 例外：nvim 的 LazyVim 在运行时还需要写锁文件，继续放在用户目录里，不搬进 Nix。
- fcitx5 自己的设置交给 fcitx5-configtool；`fcitx5/rime/default.custom.yaml` 属于 rime
  的文件配置，写进 Nix 没有问题。
- 应用仍然需要写入运行数据的目录照样要持久化（比如 yazi 仍保留 `.config/yazi` 和
  `.local/state/yazi`），在对应模块里用 `aohg.persistence.*` 登记。
  只读的 store 链接会让图形界面保存失败，如果 GUI 应用的配置是 store 链接，就说明
  有 bug。
- 包来源按机器分：Mech 优先 flatpak 等运行时，Legion 空间小、避免 flatpak。
  flatpak 版应用（如 localsend）在 NixOS 侧只保留端口/服务，用户级包交给 flatpak 管理。

umbriel 的配置按分类写在 `nixos/desktop/display/umbriel/` 下的模块里（appearance、
general、input、keybinds、layout、window-rules、security-rules、overview、workspaces、
include），由同目录的 `default.nix` 组合，`umbriel.nix` 引入；这些模块写
`aohg.home.users.<user>.programs.umbriel.settings`，作为默认值。主机只写和共享不同的
部分：`hosts/<Host>/nixos/desktop/umbriel-overrides.nix` 里覆盖共享已有值的叶子用
`lib.mkForce`，新增的键（`output`、Legion 的小键盘 keybinds）直接写。`output` 只出现
在主机文件里。`include.optional` 保留 `noctalia.toml`，让 Noctalia 的运行时主题仍能
注入。

### 系统级配置优先

同一份配置能放系统级就不要放 home 配置：系统级对所有用户生效，用户目录里的同名文件
仍然覆盖它，正好符合“Nix 写默认值、用户在应用里改”的分层。放系统级的写法是 NixOS
侧的 `environment.etc`，`"xdg/<app>/..."` 会落到 `/etc/xdg/<app>/`。

哪些应用有这个能力要按实际二进制确认，不要凭印象：

```sh
strings -a "$(readlink -f "$(command -v <app>)")" | grep -E "/etc/(xdg/)?<app>"
```

已确认的情况：

| 应用 | 系统级配置目录 | 结论 |
| --- | --- | --- |
| mpv | `/etc/mpv`（`mpv.conf`、`script-opts/`） | 配置写在应用模块的 `~/.config/mpv` |
| swayimg | `/etc/xdg/swayimg` | 写 `nixos/apps/Graphics/swayimg.nix` |
| fish | `/etc/fish/config.fish` | 系统级已有登录 shell 设置；用户配置由应用模块的 `aohg.home` 写 `~/.config/fish` |
| kitty、yazi、ttyper、umbriel、noctalia | 二进制里没有 `/etc` 路径 | 只能写 home（`aohg.home`） |
| go-musicfox | 只有 XDG 库的通用 `/etc/xdg`，没有应用专属路径 | 按只能写 home 处理 |
| GTK | 只有用户级 `settings.ini`（`libgtk` 里没有 `/etc/gtk-3.0`） | 只能写 home |

mpv 是例外：二进制会读 `/etc/mpv`，但配置写在应用模块（`nixos/apps/Video/mpv.nix`
的 `~/.config/mpv`），`/etc/mpv` 只由 nixpkgs 提供默认目录。

应用配置直接内联在模块里（多行文本用 `''` 字符串或 attrset），不集中到单独的数据
目录：`nixos/apps/Video/mpv.nix` 的 `mpv.conf` 和 `modernz-locale.json` 都写在这
一处；Mech 的 jellyfin-mpv-shim 需要同一份 `mpv.conf` 时也内联一份，改动要同步。

## 持久化

持久化由**各自的应用/系统模块**登记，接口是 `aohg.persistence.*`，不要直接写
`fileSystems` 的 bind mount：

- `aohg.persistence.home.directories`：主用户 home 下的目录。
- `aohg.persistence.home.files`：主用户 home 下的单文件；封装会自动用 bind mount，并由
  `systemd-tmpfiles` 开机预建（bind mount 下 KConfig/QSaveFile 的 rename 会返回 EBUSY）。
- `aohg.persistence.system.directories`：系统级路径，统一挂在 `/persistent`。

应用模块登记自己的目录（例如 glide 在 `hosts/Legion/nixos/apps/glide-browser.nix` 里
登记 `.config/glide` 和 `.mozilla/glide`）；host 的
`hosts/<Host>/nixos/system/persistence.nix` 只放主机级系统路径和 home 根等主机设置，
不要把应用目录集中搬到那里。列表按字母排序，重复条目由框架的 `lib.unique` 去掉。

home 持久化根由主机决定（Mech 是 `/persist-home` 的 btrfs 子卷，Legion 是 tmpfs 上的
`/persistent`），由封装处理，模块不需要关心。单机专属条目写在主机模块里，用
`lib.optionals (config.networking.hostName == "Mech")` 判断。

`nixos/system/persistence/` 是持久化的全部实现：`impermanence.nix` 定义接口并生成
bind mount，`btrfs-wipe.nix` 是 Mech 的 btrfs 子卷 wipe，不再作为 tack input 引入。

## 命名

- 目录使用小写 kebab-case；`hosts/<Host>/` 使用 PascalCase（必须等于
  `networking.hostName`），`apps/` 下的大类目录使用领域名。
- 文件名使用小写 kebab-case、单数；文件名就是模块名，模块名不再单独声明。移动或改名
  文件必须同步改引用它的 `imports` 列表。
- 同一个功能在系统配置和应用配置里都出现时，文件名和类目目录保持一致
  （`nixos/apps/Video/mpv.nix` 和 `nixos/apps/Terminal/fish.nix` 各自管理包和
  home 文件）。
- 单个模块不要使用 `xxx/default.nix`；`default.nix` 只用于目录本身是入口时（组合根、
  host 入口、apps 类目入口）。
- 一个文件里的选项按下面的规则排，不按字母。

## 模块注册与组合

- 增加通用功能：在对应领域目录新建模块，然后在 `nixos/default.nix` 的 `imports` 或
  `modules/local/default.nix` 的 `imports` 里加一行。**没有自动收集**：新文件不加进
  列表就不会生效，也不会报错。
- 应用模块写 `aohg.home.users.<user>.{files,xdg.*.files}` 来部署 home 文件，写
  `environment.systemPackages` 或 `aohgPkgs.<pkg>` 来装包；不要在没有导入的应用文件里
  写 `aohg.home.users.<user>` 的顶层路径前缀（顶层只出现在模块键里）。
- `nixos/apps/<大类>/` 下两种模块都允许：只装包的写
  `environment.systemPackages = [ aohgPkgs.<pkg> ];`；需要系统配置的（服务、portal、
  `environment.etc`、kernel 模块等）直接写 NixOS 选项，不要为了统一硬拆成用户包。
  GUI 应用和服务一个应用一个文件；纯 CLI 工具可以合并在一个模块里。
- 增加单机专属功能：写进 `hosts/<Host>/nixos/` 或 `hosts/<Host>/packages/`，在该主机的
  入口里加一行 import。通用模块也能被单机入口直接 import（`../../flatpak.nix`）：
  只在某台机器启用的通用功能仍放在领域目录里，不要复制进 host 目录。
- 新增服务：实现写 `modules/local/services/<name>.nix`（定义 `aohg.services.<name>`
  选项和 dinit 服务），hosts 和 nixos 里只写 `aohg.services.<name>.enable = true;`
  与参数；服务定义不要写在 hosts 或 nixos 里。本地服务用 `aohg.services.*` 而不是
  `services.*`，避免和 nixpkgs 官方的 systemd 模块同名；机器特定的值（用户、数据
  目录、接口名、主机路径）写在 nixos/ 或 hosts/ 的声明里，不要作为模块的默认值；
  模块只给与机器无关的默认（包、标准目录布局、端口列表）。
- 资源限制与隔离：cgroup v2 用 `dinit.cgroups`（stage 2 建树并写限制）+ 服务定义
  里的原生键 `"run-in-cgroup"`。`dinit.cgroups` 字段对应 systemd：
  `memoryMax`/`memoryHigh`/`memoryLow`/`memoryMin`（MemoryMax/High/Low/Min）、
  `memorySwapMax`、`cpuQuota`（百分比，转成 cpu.max）、`cpuWeight`、`pidsMax`
  （TasksMax）、`ioWeight`（IOWeight）、`ioMax`（IOReadBandwidthMax 等，原样写
  io.max）、`oomGroup`（OOMPolicy，写 memory.oom.group）。rlimit、nice、ioprio、
  oom 直接写 `dinit.services.<name>` 的原生键（`rlimit-nofile`、`nice`、
  `ioprio`、`oom-score-adj`）。每个有 `command` 的服务默认自动放进
  `/system/<name>`（stage 2 建目录，等价于 systemd 给每个服务一个 cgroup），
  限制按同名路径写在 `dinit.cgroups` 里。用户会话在 `/system/turnstiled`
  cgroup 内，turnstile 没有 cgroup 委托，用户应用不能再细分 cgroup。systemd 的
  `DeviceAllow` 依赖 eBPF，dinit 没有对应能力；`no-new-privs` 需要重新构建
  dinit 开启 capabilities。
- 增加新主机：在 `outputs.nix` 的 `nixosConfigurations` 里加一行，然后创建
  `hosts/<Name>/default.nix` 和 `hosts/<Name>/profiles/dsh.nix`。
- 增加新 input：`tack add <名字> <url>`（或手改 `.tack/pins.toml`）再 `tack update`；
  模块里用 `(import ../.tack).<name>` 或由 `_module.args` 注入。要固定到某个提交就在
  url 后面加 `?rev=<sha>`。
- 框架模块 `modules.<name>` 来自 `modules/framework/modules/default.nix` 的自动收集；
  删除目录会自动从集合里消失，但仓库里对 `modules.<name>` 的引用必须同步清理。

## 排序规则

排序只用于新写的代码或明确要求整理时；不要为了排序重排现有文件，否则 diff 会变得
难以阅读。

### 1. 模块选项——按功能主次，不按字母

模块顶层：

```
启动/硬件 → 网络 → 安全/身份 → 包管理/环境 → 本地化
→ 服务/系统 → 系统级程序 → 虚拟化 → 用户层
```

`imports` 永远放在最前面。

单个选项内部：

```
开关(enable) → 实现(package) → 身份与位置(user/group/dataDir/cacheDir/homeDirectory/workspace)
→ 端点(port/listenAddress/openFirewall) → 内容(settings/config/profile/profiles/scripts/plugins/mode)
→ 集成(dinit.serviceConfig/unitConfig/wantedBy) → 其他（就近放置，不强行字母序）
```

`enable` 永远放在第一位。没有 `enable` 的（比如 `hardware.nvidia`）按“实现 → 核心
开关 → 子功能 → 边角”排序。

聚合器（`nixos/default.nix`、`modules/local/default.nix`、
`hosts/<Host>/default.nix`）的 `imports` 按对应模块的领域分类分组，组与组之间空一行，
组首写一行 `# 领域` 形式的分类注释。

### 2. 应用自己的配置——按字母

- `programs.<应用>.settings`、`programs.mpv.config` 和内联的应用配置，键按字母。
- 包列表（`packages`、`environment.systemPackages`、`extraPackages`）按字母。
- 路径映射（`files` / `xdg.*.files`、`environment.etc`）按路径字母。
- 持久化的 `directories` / `files` 按字母，`{ directory = ...; }` 按 directory。

### 3. 不排序（顺序就是语义）

`PATH` 优先级、端口、`dinit` 服务的 `needs`/`wants`/`before`、`kernelParams`、
`substituters`、`boot.blacklistedKernelModules` 等。

字母序统一使用 `LC_ALL=C sort -f`（点文件排在前面）。

## let 与注释

- `let` 只在同一个值要用在多处（`nrs` 的子命令表 `ops`、Mech 的 `wipeSubvolume`、
  Legion 的 `numpadBinds`），或者确实需要做中间计算时使用；只用一次的值不要包成变量。
- 字体只在 `gtk.font` 写一次；`kdeglobals` 的 `font`/`menuFont`/`toolBarFont`/
  `activeFont` 用 `family,size` 短格式（`QFont::fromString` 只认 1、2 或 10–17 段），
  直接内联 `config.gtk.font.name`/`config.gtk.font.size`，`smallestReadableFont` 用
  `size - 2`，等宽字体写 `fixed`；不要另外抽 `let`，也不要抄 KDE 生成的整串
  `QFont::toString()`。
- **默认不要主动加注释。** 以下情况要写：
  - 自定义选项（`options.*`）：在选项上方说明它控制什么、默认值为什么是这个；注释里
    要标明“自定义选项”，让人知道它不是 NixOS/Home Manager 自带的。
  - 处理逻辑不直观或步骤复杂：说明为什么这样做，避免下次看不懂。
- 普通代码里，只有解释不明显的约束、已知的坑、外部耦合时才写，一般 1–2 行。
- 不要写：文件头、模块内部的分组/分区标题（比如 `# 系统基础`）、编号步骤、复述代码、
  格式约定、设计取舍的长篇论证。约定写在本文件，决策写在提交信息里。聚合器的
  `imports` 是例外，见“排序规则”。
- 反例：`# 设置用户名`、`# 系统级持久化`、`# 按字母序排列`。
  正例：`# 用 !include 而不是 nix.settings.access-tokens：...`。

## 密文

- `secrets/<name>.age` 平铺存放，不建子目录。
- 三个名字保持一致：`secrets/<name>.age` ↔ `age.secrets."<name>"` ↔ `/run/agenix/<name>`。
- `agenix-rules.nix` 的条目按密文路径字母序排列，接收者使用 `admin`/`mech`/`legion`
  变量。
- 修改密文使用 `agenix -e`；不要提交明文。

## hardware / fileSystems 与 impermanence

- `fileSystems` 全部集中在 `hosts/<Host>/nixos/system/filesystem.nix`：真实分区、持久化
  分区和 tmpfs/bind 都在这里；Mech 的 btrfs 子卷 wipe 声明在
  `hosts/Mech/nixos/system/filesystem.nix`，实现在
  `nixos/system/persistence/btrfs-wipe.nix`。
- `fileSystems` 是跨模块合并的 attrset：不同路径不会冲突；同一路径只定义一次，不要
  两边都写再 `lib.mkForce`。
- 设备 UUID 只写在 `system/filesystem.nix`：Mech 的 `/persistent`、`/persist-home` 与
  `/`、`/home` 同一块盘；btrfs wipe 从 `config.fileSystems` 派生设备，换盘只改
  `filesystem.nix`。
- 不使用磁盘 swap（`swapDevices = lib.mkForce [ ]`），swap 由 zram-swap 任务提供，
  写在 `hosts/<Host>/nixos/system/filesystem.nix` 和 `hardware/power.nix`。
- `fileSystems.*.options` 只写非默认项（XFS 的 `rw`、`relatime`、`inode64` 等默认值不写）。
- 不要整目录持久化 `/etc` 下由 NixOS 生成的目录（比如 `/etc/tuned`）：bind mount 会
  盖住 NixOS 生成的配置，服务可能无法启动。只持久化运行时状态文件，并确认生成的配置
  仍然存在。

## 改完怎么验证、怎么提交

```sh
git diff                       # 先确认只动了应该改的行
nix-instantiate default.nix -A nixosConfigurations.Mech.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.Legion.config.system.build.toplevel
bash scripts/check.sh          # 运行态快速检查
bash scripts/verify.sh         # 装机后自检（也可 nrs verify）
```

框架改动再跑（只求值，不启动 QEMU）：

```sh
cd modules/framework
for t in dinit dinit-udev dinit-desktop dinit-user boot dhcpcd firewall multi-node; do
  nix-instantiate tests -A "$t"
done
```

纯文档/注释改动不需要重新 build。

判断是否只是排版改动：

- 纯顺序/注释调整应该保持 **system store path 不变**；如果变了，说明有语义变化，
  需要检查。可以用
  `nix eval --raw --file default.nix nixosConfigurations.Mech.config.system.build.toplevel.drvPath`
  前后对比。
- 涉及持久化时，比较两台机器的 `aohg.persistence`，确认没有意外增删。
- 包集合用 `nix store diff-closures <旧> <新>` 确认没有增删。
- 修改密码/密钥相关配置时，检查 `age.secrets."<name>".path` 和 `mihomo.service` 的
  `LoadCredential`。

提交：

- 只有用户明确要求提交时才 commit/push，不要顺便提交。
- 一次提交只做一件事；提交信息写清楚做了什么、为什么，不要只写“更新配置”。
- 本树和仓库根的 `systemd/` 是两套独立配置；改动前确认 `git diff` 的路径只在目标
  子树内，不要顺手同步复制。

## 写 AGENTS 和 README

两个文件分工不同，不要互相抄：

- `README.md` 给第一次看仓库的人：这个仓库是什么、两台机器怎么保存状态、目录结构、
  常用命令，最后指向 AGENTS。不写具体规则。
- `AGENTS.md` 给要改仓库的人（和 AI）：目录职责、命名、排序、配置边界、密文、
  持久化、验证、提交和常见坑。不写仓库导览。

写作要求：

- 只写当前版本的状态：不写“以前怎样、现在改成怎样”、迁移说明或历史对比；文档要能
  直接描述当前仓库，而不是描述本次改动。
- 用精确、易懂的书面表达，不要为了短而压缩；也不要用“要留的”“规矩”这类过于口语
  的说法。
- 术语要准确：比如 `outputs.nix` 是“输出入口”，`.tack/pins.toml` 是“依赖清单”，
  不要笼统地都叫“启动文件”。
- 新增规则前先检查是否和已有规则冲突（例如“按字母排序”和“不要重排现有文件”）；有
  冲突就写清楚适用条件。
- 目录结构、模块名、持久化范围变化时，同步更新 README 的目录树和 AGENTS 的对应条目。
- 文档改动只改相关段落，不要顺手重排全文；改完用 `git diff` 检查。

## 常见坑

- 未经允许不要改结构：如果只需要加一行或改一个值，就只动那一行；不要把
  `foo.bar = [...]` 改成嵌套 attrset，也不要顺便重排或重命名。即使求值结果相同，
  结构改动也算越界，请先询问；结构一旦改动，commit 的 diff 会变成整块重写，很难
  看出真正改了什么。
- 不是 flake，Nix 直接读工作区，新文件不需要 `git add` 也能求值；但提交时别忘
  把它们加进去，否则下次 clone 会缺文件。
- 持久化路径大小写敏感：`.config/qBittorrent`（q 小写、B 大写），不是
  `.config/QBittorrent`；`.local/share/qBittorrent` 也要单独登记。改完清单跑
  `bash scripts/verify.sh`，它会把持久化根里未登记的内容列出来。
- 对比“有没有丢东西”时，基准要选**这台机器实际跑过的配置**，或者直接以
  `/persistent` 的实际内容为准。
- VirtualBox 只属于 Mech，由 `hosts/Mech/default.nix` 引入
  `nixos/apps/System/virtualbox.nix`；不要放进 `nixos/default.nix`。
- 新模块没有加进 `imports` 列表：配置静默不生效，没有报错。改完用
  `nix-instantiate --eval --strict --json -A nixosConfigurations.<Host>.config.aohg.home.users.aohg.files default.nix`
  之类的命令确认内容确实进来了。
- 移动模块文件会让文件内的相对路径失效：`../../secrets/*.age` 和
  `../../../modules/local/...` 都按目录层级写，移动后要同步加或减 `../`。
- `nix fmt` 会把整个仓库重排，没有得到允许不要全量运行；`nix fmt` 由人决定。
- `umbriel-portals.conf` 放在 `nixos/desktop/display/umbriel.nix`，用 `environment.etc`
  手写；不要使用 `xdg.portal.config`，它会多装一套 portal 栈并改写环境变量，却只生成
  同一个文件。
- `.tack/default.nix` 是 tack 生成的解析器（带 `tack-managed` 头），不要手改；依赖只改
  `.tack/pins.toml` 然后 `tack update`。删掉那一行头注释可以让 tack 不再维护它。
  框架的 `.tack` 也一样，`nrs update` 会一并更新。
- 非 flake 的构建命令带 `-f default.nix`，`nixos-rebuild` 用 `--file`/`--attr`
  （`--attr nixosConfigurations.<Host>`）；`nix flake check`、`nix fmt` 这类 flake
  专属命令不可用。
- `dinit.legacy` 选项仍然存在，但当前树保留的服务模块不再定义 inert 的 legacy
  服务（例外是未使用的 `programs/cosmic-greeter`、`programs/regreet` 和测试里的
  dnsmasq 等）。新增服务时，模块（`modules/`）里直接写 dinit-service(5) 原生键
  （`type`、`command`、`depends-on`、`log-type` 等），这就是对外模块的实现层，
  不需要经过封装。`nixos/`、`hosts/` 里的外部声明才用语义键：`command`、
  `type`（默认 `process`）、`needs`（`depends-on`）、`wants`（`waits-for`）、
  `restart`、`user`、`workingDir`、`envFile`、`ready`、`logfile`，由
  `modules/framework/modules/dinit/service.nix` 渲染成 dinit 键；少见键放
  `extraConfig`。一次性的 `dinit.tasks` 同理。不要以为设置了
  `services.<name>.enable = true` 就一定会启动。
- 从旧提交恢复 `modules/framework/modules/services/` 里的模块时，先确认它没有和
  `modules/dinit/services.nix` 里的手写服务重名；恢复的 legacy 定义不会运行。
- 用户 home 的路径只在 `aohg.home.users.<user>` 里出现；应用模块里直接写
  `aohg.home.users.aohg.xdg.config.files."..."`，不要写 `hjem`（本树没有 hjem）。
- 两套配置树都可以日用：当前 Mech 运行 dinit 版，`systemd/` 是完整回退；不要因为
  README 之外的旧笔记就假定 dinit 是实验性的。
