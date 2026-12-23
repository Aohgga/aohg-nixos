# 通用 XDG portal 接口。
{
  config,
  lib,
  ...
}:
let
  cfg = config.aohg.portal;
in
{
  options.aohg.portal.portals = lib.mkOption {
    type = lib.types.listOf lib.types.package;
    default = [ ];
    description = "portal 实现包列表。";
  };

  options.aohg.portal.fileChooser = lib.mkOption {
    type = lib.types.str;
    default = "gtk";
    description = "FileChooser portal 后端名。";
  };

  config =
    { xdg.portal.portals = cfg.portals; };
}
