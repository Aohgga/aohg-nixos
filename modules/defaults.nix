{ lib, den, ... }:
{
  den.default = {
    nixos.system.stateVersion = lib.mkDefault "26.11";
    # 从 den.hosts.<name> 派生 hostName，host aspect 不再手写 networking.hostName
    includes = [ den.batteries.hostname ];
  };

  # 保留 "user"：mkDefault 会覆盖 schema 自带默认值 [ "user" ]，
  # 少了它 user class 的内容无法投递到 host。
  den.schema.user.classes = lib.mkDefault [
    "user"
    "homeManager"
  ];

  # hosts 接收 users 通过 provides.to-hosts 提供的配置；
  # user-aspects 允许 user aspect 里携带 nixos class 内容（Den 提示的显式声明）。
  den.schema.host.includes = [
    den.batteries.mutual-provider
    den.batteries.user-aspects
  ];
}
