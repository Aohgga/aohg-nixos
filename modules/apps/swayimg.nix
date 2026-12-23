{ lib, pkgs, ... }:
{
  options.aohg.apps.swayimg.package = lib.mkOption {
    type = lib.types.package;
    default = pkgs.swayimg;
    description = "swayimg 包；主机可选用带补丁的构建。";
  };
}
