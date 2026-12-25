# 主用户账户声明：aohg.user 使用与 users.users.<name> 相同的完整子模块，
# 内部生成 users.users.aohg。
{ config, lib, options, ... }:
{
  options.aohg.user = lib.mkOption {
    type = options.users.users.type.nestedTypes.elemType;
    default = { };
    description = "Primary user account，选项与 users.users.<name> 相同。";
  };

  config = {
    aohg.user.name = lib.mkOverride 900 "aohg";
    users.users.aohg = config.aohg.user;
  };
}
