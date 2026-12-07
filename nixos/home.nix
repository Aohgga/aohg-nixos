# 共享的 hjem 连接：用户、其家目录、umbriel hjem 模块以及
# 共享的 home 目录树。主机特定的 umbriel 覆盖仍留在 hosts/<Host> 中。
{
  config,
  umbrielPkg,
  umbrielSrc,
  ...
}:
{
  hjem.clobberByDefault = true;

  hjem.extraModules = [ (import (umbrielSrc + "/nix/hjem-module.nix")) ];

  hjem.users.aohg = {
    user = "aohg";
    directory = config.users.users.aohg.home;
    # 用户模块（顺序与旧 home 树相同）
    imports = [
      ./system/user-dirs.nix
      ./desktop/input/input-method.nix
      ./desktop/input/wl-kbptr.nix
      ./desktop/umbriel.nix
      ./desktop/theme/kitty-fonts.nix
    ];
    programs.umbriel.package = umbrielPkg;
  };
}
