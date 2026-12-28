# AGENTS.md

本文件是修改本仓库的详细规则。根目录的 `AGENTS.md` 是入口，所有修改者（包括 AI）动手前应先读完本文件。

> **禁止未经授权的格式和顺序修改。** 不要改缩进、重排键、拆分或合并行、调整 import 顺序或修改嵌套结构。整理、格式化、自动重排都需要先得到用户明确同意。不要引入会做格式重排的工具。

## 目录边界

| 内容 | 位置 |
| --- | --- |
| 构建入口、profile 构建器、dinit framework | `system/` |
| 主机入口和主机声明配置 | `hosts/<Host>/` |
| 三台主机共享的声明配置 | `config/` |
| 共享模块定义和主机专属模块定义 | `modules/` |
| 本地包、包补丁、overlay | `pkgs/` |
| 共享主题、补丁等静态资源 | `resources/` |
| agenix 密文 | `secrets/` |
| 维护、检查和更新脚本 | `scripts/` |
| 版本 pin | `npins/` |

`hosts/<Host>/` 固定按 `apps/`、`desktop/`、`system/`、`hardware/` 分类，入口是 `default.nix`。根 `config/` 只按 `apps/`、`desktop/`、`system/` 分类，没有 `hardware/`。`modules/tb321fu/` 存放 TB321FU 专属模块定义。

## 声明配置与模块定义

这是本仓库最重要的分层：

- `hosts/`、`config/` 只能放**声明式配置**：设置选项、包安装、路径、服务启用、home 文件和 import。
- `modules/` 才能放**模块定义**：`options`、`mkOption`、`mkEnableOption`、服务/任务实现、dinit 服务封装。
- `hosts/`、`config/` 中出现模块定义是不允许的；需要新选项或实现时，在 `modules/` 新建模块，然后由声明配置 import 和设置。
- TB321FU 的专属模块在 `modules/tb321fu/`，`hosts/tb321fu/` 只放声明配置。
- 通用逻辑不要复制到各主机；能共享的声明进入 `config/`，能共享的实现进入 `modules/`。

### 主机与共享配置

- 主机硬件相关的配置属于 `hardware/`：音频、蓝牙、显卡、电源、udev、显示/输入等设备差异依据实际内容放在对应主机分类中；字体配置也保留在主机。
- 其余应用、桌面和系统配置优先采用通用实现；确实与设备绑定的部分留在主机。
- 主机 `apps/`、`desktop/`、`system/`、`hardware/` 允许为空；没有主机专属内容时不要把通用文件复制回来。
- 共享应用放在 `config/apps/`。Mech 和 Legion 通过 `config/apps/default.nix` 导入共享 bundle；TB321FU 按需显式导入共享应用文件。
- 共享桌面配置放在 `config/desktop/`；共享系统声明放在 `config/system/`。
- 模块注册不是自动收集：新增共享模块要加入对应聚合器的 `imports`；新增应用通常要加入 `config/apps/default.nix` 或主机 import；新增 TB321FU 模块要加入 `hosts/tb321fu/default.nix` 或对应 import 列表。漏加 import 不会报错，只会静默不生效。

## 包与包更新

- 包定义、`overrideAttrs`、补丁和生成包必须放在 `pkgs/`；不要写进 `hosts/` 或 `config/`。配置层只接受 `environment.systemPackages` 或 `pkgs.<name>` 这类包使用声明。
- 托管在 `pkgs/updatable.txt` 的本地包通过 `nrs update` 或 `nrs bump <pkg>` 更新。包目录可以带 `nix-update.args`。
- `nrs update` 还会运行 `npins update`；`nrs bump` 只更新指定的本地包。
- 依赖 nixpkgs 的包随 `npins` 的 nixpkgs pin 更新。修改 nixpkgs 包的补丁或 override 也要放在 `pkgs/`，不要为了“统一”移进配置层。
- 当前在 `config/` 或 `hosts/` 中仍存在历史遗留的包 override/生成脚本，其迁移状态记录在 [STATUS.md](./STATUS.md)；不要继续新增此类代码。
- 本地包版本变化要复查构建和 `nrs check`，不要只改版本号。

## 模块与配置组合

- 配置层只使用公开、稳定的选项；模块内部拆分、私有路径和实现细节由模块隐藏。
- 程序和服务模块的 `enable` 默认关闭；功能的运行依赖（包、内核模块、setuid wrapper、运行时工具、用户组、portal、环境变量、运行时目录）放在该功能的模块或功能配置文件中，不拆到通用文件；服务模块可启用自身必需依赖，但不得替配置层启用无关服务。启动声明和持久化目录/文件声明写在 `config/` 或 `hosts/` 的声明配置中。
- 应用模块写 `environment.systemPackages` 安装包，写 `aohg.home` 部署用户文件；系统级 `/etc` 配置写 `environment.etc`。
- 新服务：
  - 属于某个程序的配套服务放进该程序模块，并随程序启用。
  - 不属于任何程序的通用服务放进 `modules/services/<name>.nix`，定义 `aohg.services.<name>` 选项和 dinit 服务。
  - 服务定义不要写进 `hosts/` 或 `config/`；机器特定值（用户、目录、接口、主机路径）写在声明层。
- dinit 服务直接用 dinit-service(5) 原生键（`type`、`command`、`depends-on`、`log-type`、`restart` 等）；服务模块不要依赖 systemd 的 `services.<name>` 语义。
- dinit 的 `command` 不做 shell 解析；管道、重定向或展开写成脚本或 `writeShellScript`，相关生成物按包规则放在 `pkgs/` 或模块实现中。
- 视图/桌面/应用配置要有分层意识：有运行时覆盖机制的应用（例如 noctalia）只写 Nix 默认；有图形设置界面的应用不要用 Nix 锁死配置文件；无图形界面的应用只写与上游不同的设置。应用仍需要的运行数据目录要登记持久化。
- 持久化统一通过 `aohg.persistence.{home,system}.{directories,files}` 登记，目录/文件声明放在 `config/` 或 `hosts/`；模块只提供持久化实现和选项，不要写 `aohg.persistence` 的目录/文件声明。主机放主机级路径和持久化策略。不要直接写 bind mount。
- `fileSystems` 集中在 `hosts/<Host>/system/filesystem.nix`；设备差异只放主机。btrfs wipe 和持久化实现由 `modules/persistence/` 提供。
- 资源限制通过 `dinit.cgroups` 和服务原生键声明；用户会话没有 cgroup 委托。systemd 的 `DeviceAllow` 等能力不适用于 dinit。
- 新增主机：在 `system/outputs.nix` 增加 `nixosConfigurations` 条目，创建 `hosts/<Name>/default.nix`。TB321FU 的 `system` 为 aarch64。

## 命名、排序与注释

- 目录使用小写 kebab-case；主机目录使用 PascalCase 且必须等于 `networking.hostName`；`apps/` 下大类使用现有领域名。
- 文件名使用小写 kebab-case、单数；文件名就是模块名。移动或改名文件必须同步更新所有 `imports`。
- 文件首行没有例外时不要写文件头或模块标题；模块实现中的自定义选项要有选项说明；非直觉逻辑、兼容性和已知坑应写 1–2 行注释。
- 新增选项和包列表按功能主次排序；应用配置、路径映射和持久化列表按字母排序。既有文件不要为了“统一”而重排。
- `imports` 放在最前面；聚合器中的 import 按领域分组。顺序有语义的列表（`PATH`、`depends-on`、`kernelParams` 等）不得按字母重排。
- 不使用的文件、选项和变量及时清理；不要留下死代码。

## 密文与安全

- `secrets/<name>.age` 平铺存放；`secrets/<name>.age`、`age.secrets."<name>"`、`/run/agenix/<name>` 三处名称一致。
- `agenix-rules.nix` 按密文路径字母序排列，接收者使用现有身份别名。
- 修改密文使用 `agenix -e`；不要提交明文。不要把 access token、私钥或解密内容写入文档、日志或仓库。
- 如发现敏感值曾在日志或对话中暴露，按实际暴露范围轮换；不要在修复中复述该值。

## 修改后的验证

纯文档改动不需要构建；任何配置/模块/包改动都要先验证：

```sh
cd system
nix-instantiate default.nix -A nixosConfigurations.Legion.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.Mech.config.system.build.toplevel
nix-instantiate default.nix -A nixosConfigurations.tb321fu.config.system.build.toplevel
```

在 x86_64 上可以求值；构建 TB321FU 的 `bootFiles` 需要 aarch64 builder 或 qemu-user。框架改动再跑：

```sh
cd system/framework
for t in dinit dinit-udev dinit-desktop dinit-user boot dhcpcd firewall multi-node; do
  nix-instantiate tests -A "$t"
done
```

运行态检查：

```sh
scripts/check.sh
scripts/verify.sh
nrs verify
```

涉及 host/配置的改动要确认三台主机都能求值；涉及包变更要比较 closure 或至少检查构建结果；涉及持久化的改动要对比 `aohg.persistence`，避免意外增删。

## 常见坑

- 文件移动后相对 import 会失效；`modules/tb321fu/` 与 `hosts/tb321fu/` 的文件深度不同，迁移时不能只移动文件。
- `modules/` 里的模块必须在聚合入口 import；`hosts/` 的声明文件也必须由主机入口 import，否则静默不生效。
- 配置层新增模块定义、模块层写死主机值、`pkgs/` 的包定义写进配置层，都会破坏分层。
- `nrs switch` 会重载活跃用户的 dinit 服务并重启 Noctalia；它不是原子更新，内核、initrd、dinit、glibc 和核心服务变更需要 `nrs boot` + 重启。
- `markdown` 文档保持 `docs/*.md` 单层结构；不要重新引入 `docs/dinit/`。
- 提交前先看 `git diff`，一次提交只做一件事；只有用户明确要求时才提交或推送。
