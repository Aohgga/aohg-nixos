# aohg-nixos

我的 NixOS 配置。依赖用 tack 钉在 `.tack/`，入口是根目录的 `default.nix`；所有模块
都是 NixOS 模块，用 `imports` 列表组装；home 侧用 hjem。两台机器都用 impermanence
管理系统状态：系统盘上的改动在重启后不会保留，需要保留的文件或文件夹放在单独的分区里。

- **Mech**：根目录和 home 是 btrfs 子卷，每次开机把旧子卷改名归档，再新建一份空的；
  需要保留的内容放在 `/persistent` 和 `/persist-home`。
- **Legion**：根目录和 home 直接挂在内存里（tmpfs），重启后清空；
  需要保留的内容放在 XFS 分区的 `/persistent`。

NixOS 侧和 home 侧物理分开：`nixos/` 放系统配置，`home/` 放用户配置
（hjem 用户模块）。一个功能如果两边都要配置，就写两个文件，文件名相同、分别放在
两棵树下。用户模块在 `home/default.nix` 里通过 `hjem.users.<user>.imports`
挂载，所以文件里直接写 `xdg.*.files`，不写路径前缀。hjem 不装软件，软件包统一在
`nixos/apps/<大类>/` 里用 `users.users.<user>.packages` 安装。
`nixos/default.nix`、`home/default.nix` 是通用组合根，`hosts/<Host>/default.nix` 是
各机的入口。

依赖清单是 `.tack/pins.toml`，锁定结果是 `.tack/pins.lock.json`（`tack update` 维护）。
`import ./.tack` 解出各依赖的 flake outputs，`default.nix` 把它交给 `outputs.nix`，
后者只给出各机的 `nixosConfigurations`。

修改之前请先读 [AGENTS.md](./AGENTS.md)：目录职责、命名、排序、密文、验证和提交的
规则都在那里。

```
default.nix             入口：import ./.tack，再交给 outputs.nix
outputs.nix             nixosConfigurations
.tack/                  pins.toml（依赖清单）、pins.lock.json（锁定）、生成的解析器
nixos/                  与机器无关的系统配置
├── default.nix         通用组合根（imports 列表）
├── system/
│   ├── aohg/           primary-user（自定义选项）
│   ├── boot/boot.nix
│   ├── core/           environment hjem nix overlays user
│   ├── locale/         i18n
│   ├── network/        networking proxy
│   ├── persistence/    aohg 接口 + impermanence 精简版 + btrfs wipe
│   ├── security/       agenix security
│   ├── services/       dsh flatpak hardware-tuning
│   ├── storage/        fstrim journald
│   └── tools/          nrs
├── desktop/
│   ├── display/        display-manager umbriel
│   ├── input/          input-method wl-kbptr ydotool
│   └── theme/          fonts theme
└── apps/               按 freedesktop 主分类分目录
    ├── AudioVideo/     bilibili-tui gpu-screen-recorder mpv musicfox wiremix
    ├── Development/    editor tools
    ├── Education/      ttyper
    ├── Game/           prismlauncher steam
    ├── Graphics/       swayimg
    ├── Network/        localsend qbittorrent wget yt-dlp
    ├── Office/         bookokrat glow
    ├── System/         cli-tools kitty luciole vm-curator virtualbox yazi
    └── Utility/        app2unit tree

home/                   与机器无关的用户配置（hjem 用户模块）
├── default.nix         挂载点：hjem.users.<user>.imports
├── core/user.nix       XDG 用户目录映射
├── desktop/
│   ├── display/        umbriel
│   ├── input/          input-method wl-kbptr
│   └── theme/          theme
└── apps/               只写配置，不装包；目录与 nixos/apps 同名
    ├── AudioVideo/     mpv musicfox
    ├── Education/      ttyper
    ├── Graphics/       swayimg
    ├── Office/         bookokrat
    └── System/         fish kitty yazi

hosts/                  每台机器的入口与专属配置
├── Mech/
│   ├── default.nix     NixOS 入口：通用 + ./nixos/ + 挂载 ./home/ 入口
│   ├── nixos/{system,desktop,apps,hardware}/
│   └── home/{desktop,apps}/
└── Legion/             同上

pkgs/                   本地维护的包（nixpkgs overlay）；updatable.txt 是跟上游版本的包列表
scripts/                维护脚本：update-pkgs.nix（nrs bump 的入口）、verify.sh（激活后自检）
secrets/*.age           agenix 密文，接收者写在 agenix-rules.nix
```

## 组织方式

功能按**领域**组织，不按系统 / 用户分层切分——同一功能在两侧放同名文件：软件装在
`nixos/apps/<大类>/`，配置（hjem）在 `home/apps/<大类>/`：

```nix
# nixos/apps/System/kitty.nix
{ pkgs, ... }:
{
  aohg.packages = [ pkgs.kitty ];
}

# home/apps/System/kitty.nix
{ ... }:
{
  xdg.config.files."kitty/kitty.conf".text = ''...'';
}
```

组合只靠 imports 列表：

| 位置 | 角色 |
| --- | --- |
| `nixos/default.nix` | 两台机器都引入的 NixOS 模块 |
| `home/default.nix` | 用户模块的挂载点 |
| `hosts/<Host>/default.nix` | 本机入口：通用模块 + 本机 system/ 模块 + 挂载本机 home 入口 |
| `hosts/<Host>/home/default.nix` | 本机 home 入口（用户模块，由主机入口挂载） |

只在某台机器上启用的通用功能（flatpak、steam、浏览器等）留在领域目录里，由该机的入口
直接 import（`../../flatpak.nix`），不要复制一份进 host 目录。

依赖方向是单向的：home 模块（`hjem.users.<user>` 的读写）不参与系统选项；反过来
NixOS 模块可以读 `config.hjem.users.<user>` 的值（比如 darklyrc 读 umbriel 的圆角）。

持久化在应用模块里用 `aohg.persistence.home.directories` / `.files` 或
`aohg.persistence.system.directories` 登记；封装（`nixos/system/persistence/aohg.nix`）
负责 home 根切换、symlink 和 `systemd.tmpfiles` 预建。

常用命令：

```sh
nix-instantiate default.nix -A nixosConfigurations.Mech.config.system.build.toplevel   # 只求值
nix build -f default.nix nixosConfigurations.Mech.config.system.build.toplevel
nix build -f default.nix nixosConfigurations.Legion.config.system.build.toplevel
nrs                          # 切换本机配置；子命令见 nixos/system/tools/nrs.md
nrs update                   # tack update，并检查本地包的上游版本
nrs bump                     # 只检查本地包，有新版本才改版本号和哈希
bash scripts/verify.sh       # 激活后自检（hjem 链接、Exec、持久化根、断链、单元）
```

## 运维

### 装一台新机器

在 live 环境里生成硬件文件：

```sh
nixos-generate-config --root /mnt
mkdir -p hosts/<Name>/nixos/system hosts/<Name>/nixos/hardware hosts/<Name>/home
```

把生成文件拆进这台机器的模块，不单独建 hardware-configuration.nix：内核模块和
`boot.initrd.*` 粘进 `hosts/<Name>/nixos/system/boot.nix`，`fileSystems` 粘进
`hosts/<Name>/nixos/system/filesystem.nix`。

然后登记这台机器：

1. `outputs.nix`：在 `nixosConfigurations` 里加一行
   `Name = mkHost ./hosts/Name/default.nix;`
2. `hosts/<Name>/default.nix`：写 NixOS 入口，`imports` 里放
   `../../nixos/default.nix`、`./system/*`、单机专属的通用模块和 `../../home/default.nix`，
   用一行 `hjem.users.<user>.imports = [ ./home/default.nix ]` 挂本机 home 入口，并声明
   `networking.hostName`、`system.stateVersion`（照抄 `hosts/Legion/default.nix`）
3. `hosts/<Name>/home/default.nix`：写 home 入口（用户模块），`imports` 里放
   本机 home 配置模块；本机专属软件包写在 `hosts/<Name>/nixos/apps/<大类>/`，
   由主机入口 `hosts/<Name>/default.nix` 引入

首次安装：

```sh
nixos-install --file default.nix --attr nixosConfigurations.<Name>
```

### 回滚

```sh
sudo nixos-rebuild switch --rollback    # 当前会话退回上一代
sudo nixos-rebuild list-generations     # 查看所有代际
```

系统起不来时，重启在 systemd-boot 菜单里选旧 generation。

### 改用户名

用户名只在 `nixos/system/core/user.nix` 的默认值里写一次，主机入口可以覆盖它。例如把
`aohg` 改成 `alice`：先改 `aohg.primaryUser.name` 的默认值（或主机里的覆盖值），再把
持久化目录从旧名迁到新名，`uid` 保持不变：

```sh
sudo mv /persist-home/home/aohg /persist-home/home/alice   # Mech：旧 → 新
sudo mv /persistent/home/aohg    /persistent/home/alice    # Legion：旧 → 新
nrs switch
```

重启后才会 bind 到新 home。

### 轮换 secrets

```sh
cd ~/.config/aohg-nixos/systemd
sudo EDITOR=nvim agenix -e secrets/<name>.age -i /etc/ssh/ssh_host_ed25519_key
sudo chown aohg:users secrets/<name>.age
nrs switch
```

新增 secret 时先在 `agenix-rules.nix` 加一行、在模块里声明 `age.secrets."<name>"`，
再用上面的命令生成密文。
