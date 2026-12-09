{ config, lib, ... }:
let
  cfg = config.aohg.primaryUser;
in
{
  options.aohg.primaryUser = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "aohg";
      description = "主用户名；主机可覆盖，home 路径、service 账户和持久化都从它派生。";
    };
    uid = lib.mkOption {
      type = lib.types.int;
      default = 1000;
      description = "固定 uid；改名时保持不变，否则持久化文件的属主会错位。";
    };
    extraGroups = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "主用户的附加组；需要额外组的模块用 aohg.primaryUser.extraGroups 追加。";
    };
  };

  options.aohg.packages = lib.mkOption {
    type = lib.types.listOf lib.types.package;
    default = [ ];
    description = "主用户的包；映射到 users.users.<user>.packages。";
  };

  # wheel 是固定的：主用户需要 sudo。
  config.users.users.${cfg.name}.extraGroups = lib.unique ([ "wheel" ] ++ cfg.extraGroups);
}
