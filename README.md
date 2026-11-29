# aohg-nixos

我的 NixOS 配置，使用 [Den](https://den.denful.dev)（aspect 组织）+ flake-parts +
flake-file。两台机器都用 impermanence 管理系统状态：系统盘上的改动在重启后不会保留，
需要保留的文件或文件夹放在单独的分区里。

- **Mech**：根目录和 home 是 btrfs 子卷，每次开机把旧子卷改名归档，再新建一份空的；
  需要保留的内容放在 `/persistent` 和 `/persist-home`。
- **Legion**：根目录和 home 直接挂在内存里（tmpfs），重启后清空；
  需要保留的内容放在 XFS 分区的 `/persistent`。

`modules/` 下每个 `.nix` 都是 flake-parts 模块，`import-tree` 会自动收集。功能用 Den 的
**aspect** 定义：一个 aspect 可以同时携带 nixos 和 homeManager 两份配置，所以一个功能
只写一个文件。

主机与用户由 `den.hosts` 声明；`features/profiles.nix` 把全部功能聚合成一个 `common`，
由用户 aspect include。用户侧 include 让双 class aspect 两边同时生效：homeManager 进
home-manager，nixos 内容经 user→host transition 进 host。host 只 include 单机硬件与
专属功能；主机专属的用户配置用 qualified aspect（`den.aspects."aohg@Mech"` 这种名字）。

`flake.nix` 由 flake-file 从各模块的 `flake-file.inputs` 收集生成，不要手改。

修改之前请先读 [AGENTS.md](./AGENTS.md)：目录职责、命名、排序、密文、验证和提交的
规则都在那里。

```
modules/
├── flake-file.nix       引入 flake-file 并声明基础 inputs
├── dendritic.nix        接入 Den 的 dendritic flake 模块，声明 den input
├── defaults.nix         stateVersion、schema、host includes 默认值
├── hosts.nix            host/user 实体和全局 user aspect
├── features/            多台机器通用的功能
│   ├── profiles.nix     common 聚合（组合根）
│   ├── apps/            应用，按领域细分
│   │   ├── browser/     浏览器
│   │   ├── cli/         命令行工具
│   │   ├── editor/      编辑器
│   │   ├── file/        文件管理器
│   │   ├── game/        游戏平台
│   │   ├── media/       播放器、音乐、看图
│   │   ├── net/         下载与局域网传输
│   │   ├── office/      办公
│   │   └── term/        终端与终端工具
│   ├── desktop/         桌面层
│   │   ├── display/     登录管理器、合成器
│   │   ├── input/       输入法、指针
│   │   └── theme/       主题、字体
│   └── system/          系统层
│       ├── boot/        启动
│       ├── core/        nix、环境、用户、home-manager 接入
│       ├── locale/      本地化
│       ├── network/     网络与代理
│       ├── security/    agenix、加固
│       ├── services/    常驻服务（flatpak、虚拟化、dsh、调优）
│       ├── storage/     持久化、日志、fstrim
│       └── tools/       维护命令（nrs）
└── hosts/               只属于某台机器的配置
    ├── Mech/            default.nix（host aspect）、home.nix（"aohg@Mech"）、apps/、desktop/、hardware/、system/
    └── Legion/          同上

config/umbriel/          umbriel 的纯数据配置（不是模块，不会被 import-tree 收集）
secrets/*.age            agenix 密文，接收者写在 agenix-rules.nix
```

## 组织方式

功能按**领域**组织，不按 NixOS / Home Manager 分层切分——一个功能需要的 nixos 配置、
homeManager 配置、包、持久化条目都写在同一个 aspect 里：

```nix
{ den, ... }:
{
  den.aspects.kitty = {
    homeManager = { pkgs, ... }: {
      programs.kitty.enable = true;
    };
  };
}
```

组合分两处：

| 位置 | 角色 |
| --- | --- |
| `features/<层>/<类>/` | 功能 aspect 定义（`den.aspects.<name>`），三层从底到顶 `system` → `desktop` → `apps` |
| `features/profiles.nix` | 组合根：把全部功能聚合成 `common`，由用户 aspect include |
| `hosts/<Host>/` | 部署目标：host aspect（`den.aspects.<Host>`）只 include 单机硬件与专属功能；`home.nix` 放 qualified 用户 aspect |

依赖方向是单向的：右边的层可以读左边层定义的选项，反过来不行。唯一例外是
`local.persistence`——它是所有层都能登记的注册表。`hosts/<Host>/hardware/` 位于最底层，
只描述这台机器是什么（硬件扫描结果、GPU、声卡、蓝牙），不承载通用策略。

文件放在哪个目录**不影响 aspect 名**：aspect 名来自文件内容里的 `den.aspects.<name>`，
移动文件不需要改任何 `includes`。

常用命令：

```sh
nix flake check --no-write-lock-file   # 只检查配置能否求值，不构建
nix run .#write-flake                   # 改了 flake-file.inputs 后重新生成 flake.nix
nix build .#nixosConfigurations.Mech.config.system.build.toplevel
nix build .#nixosConfigurations.Legion.config.system.build.toplevel
nrs                          # 切换本机配置；也可以接 boot / test / build / dry-activate
nix fmt                      # 用 nixfmt 格式化；会重排整个仓库，按 AGENTS 的规则慎用
```

## 运维

### 装一台新机器

在 live 环境里生成硬件文件：

```sh
nixos-generate-config --root /mnt
mkdir -p modules/hosts/<Name>/hardware modules/hosts/<Name>/system
```

把生成文件的内容粘进 `modules/hosts/<Name>/hardware/hardware-configuration.nix`，外面包一层
`den.aspects.<Name>Hardware` 的 nixos class——`modules/` 下的文件都会被 `import-tree` 当
flake-parts 模块收集：

```nix
{ ... }:
{
  den.aspects.<Name>Hardware = {
    nixos = { config, lib, modulesPath, ... }: {
      # /mnt/etc/nixos/hardware-configuration.nix 的内容
    };
  };
}
```

然后在三处登记这台机器：

1. `modules/hosts.nix`：加 `den.hosts.x86_64-linux.<Name>.users.aohg = { };`
2. `modules/hosts/<Name>/default.nix`：写 host aspect，`includes` 只列本机硬件 aspect 和
   单机专属功能（照抄 `hosts/Legion/default.nix` 的结构）
3. `modules/hosts/<Name>/home.nix`：写 `den.aspects."aohg@<Name>"`，放本机专属的用户包

首次安装：

```sh
git add -A
nixos-install --flake .#<Name>
```

### 回滚

```sh
sudo nixos-rebuild switch --rollback    # 当前会话退回上一代
sudo nixos-rebuild list-generations     # 查看所有代际
```

系统起不来时，重启在 systemd-boot 菜单里选旧 generation。

### 改用户名

用户名只在 `modules/features/system/core/user.nix` 的默认值里写一次，主机覆盖它。例如把
`aohg` 改成 `alice`：先改 `den.hosts` 与 qualified aspect 的名字，再改
`local.primaryUser.name` 的覆盖值，然后把持久化目录从旧名迁到新名，`uid` 保持不变：

```sh
sudo mv /persist-home/home/aohg /persist-home/home/alice   # Mech：旧 → 新
sudo mv /persistent/home/aohg    /persistent/home/alice    # Legion：旧 → 新
nrs switch
```

重启后才会 bind 到新 home。

### 轮换 secrets

```sh
cd ~/.config/aohg-nixos
sudo EDITOR=nvim agenix -e secrets/<name>.age -i /etc/ssh/ssh_host_ed25519_key
sudo chown aohg:users secrets/<name>.age
nrs switch
```

新增 secret 时先在 `agenix-rules.nix` 加一行、在模块里声明 `age.secrets."<name>"`，
再用上面的命令生成密文。
