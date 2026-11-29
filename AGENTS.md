# AGENTS.md

这是写给之后修改本仓库的人（也包括 AI）的规则，动手前请先读完。

## 仓库模型

- 使用 [Den](https://den.denful.dev)（aspect-oriented、context-driven）+ flake-parts：
  `modules/` 下每个 `.nix` 都是 flake-parts 模块，`import-tree` 会自动收集。
- 功能用 `den.aspects.<name>` 定义：一个 aspect 同时携带 nixos / homeManager 等 class
  的配置，因此一个功能只写一个文件。
- 主机与用户由 `den.hosts.<system>.<Host>.users.<user>` 声明，Den 据此生成
  `nixosConfigurations`（没有 `machine.nix` 之类的生成器）。
- 组合分两处：
  - `features/profiles.nix` 把全部功能 aspect 聚合成一个 `common`，由用户 aspect include；
  - host aspect（`hosts/<Host>/default.nix`）只 include 单机硬件与专属功能；
  - 全局用户配置是 `den.aspects.<user>`（`modules/hosts.nix`），主机专属用户配置用
    qualified aspect `den.aspects."<user>@<Host>"`（`hosts/<Host>/home.nix`）。
- **Den 语义**：功能 aspect 一律从 user 侧 include（`common`），双 class aspect 的
  homeManager 内容进 home-manager，nixos 内容经 user→host transition 进入 host；该行为
  由 `modules/defaults.nix` 的 `den.batteries.user-aspects` 显式声明。host aspect 里的
  `homeManager` 内容不会转发给 users，主机的用户配置必须用 qualified aspect。
- 单段聚合依赖「一个用户」：多用户时每个用户都会带一遍 host 配置，列表类选项会重复。
  加第二个用户之前，先把纯 nixos 的 aspect 拆回 host include。
- `flake.nix` 是 `flake-file` 生成的产物，不要手改；生成入口是
  `inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules)`。
- 模块需要的 flake input 在模块里用 `flake-file.inputs.<name>` 声明；基础 inputs 在
  `modules/flake-file.nix`。改完运行 `nix run .#write-flake` 重新生成 `flake.nix`。
- `modules/dendritic.nix` 接入 Den 的 dendritic flake 模块（它和 flake-file 的
  dendritic 模块成对 import，缺一不可），并声明 `den` 这个 input。
- `modules/defaults.nix` 放 Den 的全局默认：stateVersion、hostName（`den.batteries.hostname`）、
  user classes、host includes。hostName 由 `den.hosts.<name>` 派生，host aspect 不要手写
  `networking.hostName`。
- home-manager 的 NixOS 模块由 Den 的 `homeManager` class 自动接入：`den.schema.user.classes`
  含 `homeManager` 即可，`features/system/core/home-manager.nix` 只设置 `home-manager.*`
  选项，不写 `imports = [ inputs.home-manager.nixosModules.* ]`。

## 目录职责

| 内容 | 位置 |
| --- | --- |
| 与机器无关、多台机器都能用 | `modules/features/`（`apps` / `desktop` / `system` 三层，每层再按领域分类） |
| 只对某台机器成立（硬件、GPU、分区、持久化、专属包/服务） | `modules/hosts/<Host>/`（镜像 features 的目录名） |
| 多台机器共用的功能聚合 | `modules/features/profiles.nix`（`den.aspects.common`） |
| host/user 实体声明 | `modules/hosts.nix` |
| Den 的全局默认（schema、stateVersion） | `modules/defaults.nix` |
| Den 与 flake-file 的集成 | `modules/dendritic.nix` |
| flake input 声明 | 模块里的 `flake-file.inputs`；基础 inputs 在 `modules/flake-file.nix` |
| flake 输出 | 无手写入口；`flake.nix` 由 flake-file 生成 |
| 持久化注册 | homeManager 应用用 `home.persistence`；nixos 应用用 `local.persistence`；base 在 `features/system/storage/persistence.nix` |
| 纯数据（不是模块，比如 umbriel 配置） | `config/` |
| agenix 密文 | `secrets/` |
| agenix CLI 规则 | `agenix-rules.nix`（必须放在根目录） |

`modules/hosts/<Host>/hardware/hardware-configuration.nix` 放 `nixos-generate-config`
生成的内容，外面包 `den.aspects.<Host>Hardware` 的 nixos class（`import-tree` 要求
`modules/` 下的文件都是 flake-parts 模块）；手写的硬件配置放在同目录（`audio.nix`、
`bluetooth.nix`、`graphics.nix`、`reims-vgpu.nix`），启动相关放在 `<Host>/system/boot.nix`。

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
- 例外：KDE 的 `kdeglobals` 由图形界面写入，但本机不使用 KDE 设置界面，只用它设置
  主题；文件已经持久化并且可写，所以保留 `qt.kde.settings`。
- 例外：nvim 的 LazyVim 在运行时还需要写锁文件，继续放在用户目录里，不搬进 Nix。
- fcitx5 自己的设置交给 fcitx5-configtool；`fcitx5/rime/default.custom.yaml` 属于 rime
  的文件配置，写进 Nix 没有问题。
- 应用配置搬进 Nix 后，把它注册的持久化条目从应用模块里删掉；应用仍然需要写入
  运行数据的目录要保留（比如 yazi 仍保留 `.config/yazi` 和 `.local/state/yazi`）。
  只读的 store 链接会让图形界面保存失败，如果 GUI 应用的配置是 store 链接，就说明有 bug。
- 包来源按机器分：Mech 优先 flatpak 等运行时，Legion 空间小、避免 flatpak。
  flatpak 版应用（如 localsend）在 NixOS 侧只保留端口/服务，用户级包交给 flatpak 管理。

## 持久化注册

持久化跟着应用模块的类型走。

应用是 homeManager 模块时，用 `home.persistence`：

```nix
home.persistence."${osConfig.local.persistence.homeRoot}".directories = [ ... ];
home.persistence."${osConfig.local.persistence.homeRoot}".files = [
  { file = "..."; method = "symlink"; }
];
```

应用是 nixos 模块时，用 `local.persistence`：

```nix
local.persistence = {
  home.directories = [ ... ];
  home.files = [ { file = "..."; } ];
  system.directories = [ "/etc/..." "/var/..." ];
};
```

`local.persistence.homeRoot` 是 home 持久化根目录，默认 `/persistent`，Mech 覆盖为
`/persist-home`。单文件必须用 symlink（`home.persistence` 显式写 `method = "symlink"`，
`local.persistence.home.files` 默认就是 symlink），否则 bind mount 下 KConfig/QSaveFile
的 rename 会返回 EBUSY。注意新版 impermanence 只保留 `files` 的 `method`，
`directories` 的 `method` 已移除（目录走真 bind mount）。

`features/system/storage/persistence.nix` 持有 `baseFiles` / `baseDirectories` /
`baseSystemDirectories`：没有应用模块认领的路径放在那里。新增应用时不要往这些列表里
加条目，应在应用自己的模块里注册。

## 命名

- 目录使用小写 kebab-case；只有 `modules/hosts/<Host>/` 使用 PascalCase，并且必须等于
  `networking.hostName`。
- 文件名使用小写 kebab-case、单数；**文件路径不影响 aspect 名**，aspect 名来自文件
  内容里的 `den.aspects.<name>`：
  - `features/system/network/networking.nix` → `den.aspects.networking`
  - `features/apps/term/fish.nix` → `den.aspects.fish`
  - `hosts/Mech/system/filesystem.nix` → `den.aspects.MechFilesystem`
  - `hosts/Mech/default.nix` → `den.aspects.Mech`（host 入口）
- 一个文件里同时有 nixos 和 homeManager 配置时，合成一个 aspect 的两个 class，不要拆成
  两个文件；只有确实无关的功能才拆开。
- `features/` 分三层，每层再有二级分类：`apps/<领域>/`、`desktop/<类别>/`、
  `system/<类别>/`。`hosts/<Host>/` 镜像同一套目录名（`apps/`、`desktop/`、
  `hardware/`、`system/`），另外在 host 根放 `default.nix`（NixOS 入口）和
  `home.nix`（用户入口）。
- 单个模块不要使用 `xxx/default.nix`；只有目录本身是入口时才使用 `default.nix`。
- 分类目录只有一个文件时，不必急着合并：领域含义明确的分类（如 `apps/editor`、
  `apps/file`、`system/boot`、`system/locale`、`system/tools`）可以保留，方便以后
  继续往里加；只是暂时没有归属的杂项才合并到同级目录。

## 模块注册与组合

- 本仓库的自定义选项统一放在 `local.*` 下（`local.primaryUser`、`local.persistence`），
  前缀表示“本仓库的策略”，不要用作者名或用户名，避免和登录名混淆。
- 增加功能：在 `modules/features/<层>/<类>/<name>.nix` 里定义 `den.aspects.<name>`；
  要启用就在 `modules/features/profiles.nix` 的 `common` 里按层/类分组加一行 include。
  只有单机专属的东西才写进 `hosts/<Host>/default.nix` 的 includes。
- 增加新 input：在模块里声明 `flake-file.inputs.<name>`，然后运行
  `nix run .#write-flake` 重新生成 `flake.nix`；不要手改 `flake.nix`。
- 增加新主机：在 `modules/hosts.nix` 加 `den.hosts.x86_64-linux.<Name>.users.aohg = { };`，
  创建 `modules/hosts/<Name>/default.nix`（`den.aspects.<Name>`，`includes` 只列本机
  硬件与专属功能）和 `modules/hosts/<Name>/home.nix`（`den.aspects."aohg@<Name>"`）。
- 主机专属的用户配置只能放在 qualified aspect（`den.aspects."<user>@<Host>"`）或
  `provides.to-users` 里；写进 host aspect 的 `homeManager` class 不会生效。
- 双 class aspect（比如 theme、umbriel、input-method）放在 `home` 段，由 user include；
  它的 nixos 内容会经 transition 进入 host，不要同时在 host 的 `includes` 里再放一次，
  否则列表类选项会重复。
- 一个文件定义多个 aspect 时，按 class 排序：**nixos 在前、homeManager 在后**，同类按
  名字排序。
- 新文件如果没有执行 `git add`，flake 就看不到；构建前请先 `git add`。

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
→ 集成(systemd/serviceConfig/unitConfig/wantedBy) → 其他（就近放置，不强行字母序）
```

`enable` 永远放在第一位。没有 `enable` 的（比如 `hardware.nvidia`）按“实现 → 核心
开关 → 子功能 → 边角”排序。

聚合器（`features/profiles.nix`、`hosts/<Host>/default.nix`）的 `includes` 按对应
aspect 的源码目录分类分组，组与组之间空一行，组首写一行 `# 层/类` 形式的分类注释。

### 2. 应用自己的配置——按字母

- `programs.<应用>.settings`、`programs.mpv.config`、`config/` 下的应用配置，键按字母。
- 包列表（`home.packages`、`environment.systemPackages`、`extraPackages`）按字母。
- 路径映射（`home.file`、`xdg.configFile`、`xdg.dataFile`、`environment.etc`）按路径
  字母。
- 持久化的 `directories` / `files` 按字母，`{ directory = ...; }` 按 directory。

### 3. 不排序（顺序就是语义）

`PATH` 优先级、端口、`systemd` 的 after/before/requires、`kernelParams`、
`substituters`、`boot.blacklistedKernelModules` 等。

字母序统一使用 `LC_ALL=C sort -f`（点文件排在前面）。

## let 与注释

- `let` 只在同一个值要用在多处（agenix 公钥、`fm`、Mech 的 UUID），或者确实需要做
  中间计算（`hostNames`）时使用；只用一次的值不要包成变量。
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
  `includes` 是例外，见“排序规则”。
- 反例：`# 设置用户名`、`# 系统级持久化`、`# 按字母序排列`。
  正例：`# 用 !include 而不是 nix.settings.access-tokens：...`。

## 密文

- `secrets/<name>.age` 平铺存放，不建子目录。
- 三个名字保持一致：`secrets/<name>.age` ↔ `age.secrets."<name>"` ↔ `/run/agenix/<name>`。
- `agenix-rules.nix` 的条目按密文路径字母序排列，接收者使用 `admin`/`mech`/`legion`
  变量。
- 修改密文使用 `agenix -e`；不要提交明文。

## hardware / fileSystems 与 impermanence

- `hardware-configuration.nix` 放生成的内容，外面包 `den.aspects.<Host>Hardware` 的
  nixos class；手写项移到其他文件。
- `fileSystems` 是跨模块合并的 attrset：不同路径不会冲突；同一路径重复定义必须用
  `lib.mkForce` 明确覆盖（Legion 的 `/` 就是 hardware 里的 xfs 被 impermanence 用
  `lib.mkForce` 覆盖成 tmpfs）。
- 设备 UUID 只写在 `hardware-configuration.nix`：Mech 的 `/persistent`、`/persist-home`
  从 `config.fileSystems` 的 `/`、`/home` 派生。例外是 Legion 的 `/persistent`，它和
  hardware 的 `/` 是同一个分区，但根被换成了 tmpfs，换盘时要改两处。
- 不使用磁盘 swap（`swapDevices = lib.mkForce [ ]`，swap 由 zram-generator 提供）写在
  host 的 impermanence 模块里，不写进生成的 hardware-configuration.nix。
- `hardware-configuration.nix` 里的 `fileSystems.*.options` 是生成时从挂载状态读取的，
  不是手写默认值，一般不需要改动。
- 不要整目录持久化 `/etc` 下由 NixOS 生成的目录（比如 `/etc/tuned`）：bind mount 会
  盖住 NixOS 生成的配置，服务可能无法启动。只持久化运行时状态文件，并确认生成的配置
  仍然存在。

## 改完怎么验证、怎么提交

```sh
git diff                       # 先确认只动了应该改的行
git add -A                     # 新文件先加入 git，flake 才能看到
nix run .#write-flake          # 改了 flake-file.inputs 后重新生成 flake.nix
nix flake check --no-write-lock-file
nix build .#nixosConfigurations.Mech.config.system.build.toplevel
nix build .#nixosConfigurations.Legion.config.system.build.toplevel
```

纯文档/注释改动不需要重新 build。

判断是否只是排版改动：

- 纯顺序/注释调整应该保持 **system store path 不变**；如果变了，说明有语义变化，
  需要检查。可以用 `nix eval --raw .#nixosConfigurations.Mech.config.system.build.toplevel.drvPath`
  前后对比。
- 涉及持久化时，比较两台机器 `home.persistence` 与 `environment.persistence` 的并集，
  确认没有意外增删。
- 包集合用 `nix store diff-closures <旧> <新>` 确认没有增删。
- 修改密码/密钥相关配置时，检查 `age.secrets."<name>".path` 和 `mihomo.service` 的
  `LoadCredential`。

提交：

- 只有用户明确要求提交时才 commit/push，不要顺便提交。
- 一次提交只做一件事；提交信息写清楚做了什么、为什么，不要只写“更新配置”。

## 写 AGENTS 和 README

两个文件分工不同，不要互相抄：

- `README.md` 给第一次看仓库的人：这个仓库是什么、两台机器怎么保存状态、目录结构、
  常用命令，最后指向 AGENTS。不写具体规则。
- `AGENTS.md` 给要改仓库的人（和 AI）：目录职责、命名、排序、配置边界、密文、
  持久化、验证、提交和常见坑。不写仓库导览。

写作要求：

- 用精确、易懂的书面表达，不要为了短而压缩；也不要用“要留的”“规矩”这类过于口语
  的说法。
- 术语要准确：比如 `modules/dendritic.nix` 是“把 Den 的 dendritic flake 模块接入”，
  不是笼统的“启动文件”。
- 新增规则前先检查是否和已有规则冲突（例如“按字母排序”和“不要重排现有文件”）；有
  冲突就写清楚适用条件。
- 目录结构、aspect 名、持久化范围变化时，同步更新 README 的目录树和 AGENTS 的对应条目。
- 文档改动只改相关段落，不要顺手重排全文；改完用 `git diff` 检查。

## 常见坑

- 未经允许不要改结构：如果只需要加一行或改一个值，就只动那一行；不要把
  `foo.bar = [...]` 改成嵌套 attrset，也不要顺便重排或重命名。即使求值结果相同，
  结构改动也算越界，请先询问；结构一旦改动，commit 的 diff 会变成整块重写，很难
  看出真正改了什么。
- 忘记执行 `git add`：`error: Path '...' is not tracked by Git`。
- 移动模块文件会让文件内的相对路径失效：`../../../secrets/*.age` 和
  `import ../../../config/umbriel` 都按目录层级写，移动后要同步加或减 `../`。
  （aspect 名由文件内容决定，路径变化本身不影响引用。）
- 在 `features/profiles.nix` 重排 includes 时漏掉 aspect → 包闭包会缺少内容；检查
  `nix eval .#nixosConfigurations.Mech.config.home-manager.users.aohg.home.packages` 和
  systemPackages 是否完整。
- 把双 class aspect 同时放进 host 和 user 侧 → 其 nixos 内容会被定义两次（列表类选项
  重复）。功能全部走 user 侧的 `common`，host 不要再 include 同一批 aspect。
- host aspect 的 `homeManager` class 不会进用户配置：主机专属的用户包必须写在
  qualified aspect 里。
- `den.schema.user.classes` 用 `lib.mkDefault` 会覆盖 schema 自带的默认值 `[ "user" ]`：
  漏掉 `"user"` 时 user class 的内容不会投递到 host，也没有报错。
- hostName 用 `den.batteries.hostname` 从 `den.hosts.<name>` 派生；手写
  `networking.hostName` 会和它竞争，改名时容易忘。
- `nixfmt` 会把整个仓库重排，没有得到允许不要全量运行；`nix fmt` 由人决定。
- `config/umbriel/` 是纯数据，不会被 import-tree 收集，修改它不会产生新 aspect。
- `umbriel-portals.conf` 放在 `modules/features/desktop/display/umbriel.nix`，使用
  `xdg.configFile` 手写；不要使用 `xdg.portal.config`，它会多装一套 portal 栈并改写
  环境变量，却只生成同一个文件。
