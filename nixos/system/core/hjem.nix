{ inputs, config, ... }:
let
  user = config.local.primaryUser.name;
in
{
  imports = [ inputs.hjem.nixosModules.default ];

  hjem = {
    # 从 home-manager 迁移过来时目标位置是旧的符号链接，允许直接覆盖。
    clobberByDefault = true;

    # 各用户共享的模块：umbriel 自带 hjem 模块，引入后可以用
    # hjem.users.<user>.programs.umbriel.* 写合成器配置。
    extraModules = [ inputs.umbriel.hjemModules.default ];

    # 用户模块（home/*）也能拿到 flake 输入，和 NixOS 侧的 specialArgs 对齐。
    specialArgs = { inherit inputs; };

    users.${user} = {
      user = user;
      directory = config.users.users.${user}.home;
    };
  };
}
