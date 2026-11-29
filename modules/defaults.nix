{ lib, den, ... }:
{
  den.default.nixos.system.stateVersion = lib.mkDefault "26.11";
  den.default.homeManager.home.stateVersion = lib.mkDefault "26.11";

  # 启用 home-manager class（与主配置一致）
  den.schema.user.classes = lib.mkDefault [ "homeManager" ];

  # hosts 接收 users 通过 provides.to-hosts 提供的配置；
  # user-aspects 允许 user aspect 里携带 nixos class 内容（Den 提示的显式声明）。
  den.schema.host.includes = [
    den.batteries.mutual-provider
    den.batteries.user-aspects
  ];
}
