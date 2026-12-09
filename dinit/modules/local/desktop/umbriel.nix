# 本地模块：umbriel 会话与 noctalia 服务。
#
# 对外接口：aohg.desktop.umbriel.{enable,package}、aohg.desktop.noctalia.{enable,package}。
# umbriel 的用户配置值在系统配置里设置为
# aohg.home.users.<user>.programs.umbriel.settings（由 modules/home.nix 渲染）。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.aohg.desktop.umbriel;
  noctalia = config.aohg.desktop.noctalia;
in
{
  options.aohg.desktop.umbriel = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the umbriel session.";
    };
  };

  options.aohg.desktop.noctalia = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the noctalia user service.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable { dinit.umbriel.enable = true; })
    (lib.mkIf (cfg.enable && noctalia.enable) { dinit.noctalia.enable = true; })
  ];
}
