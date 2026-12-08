# 本地模块：主用户。
#
# 对外接口：aohg.user.*（用户字段全部是选项）；用户 home 里的配置文件
# 由 aohg.home（modules/home.nix）部署。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.aohg.user;
in
{
  options.aohg.user = {
    name = lib.mkOption {
      type = lib.types.str;
      default = "aohg";
      description = "Primary user name.";
    };

    description = lib.mkOption {
      type = lib.types.str;
      default = "aohg";
      description = "GECOS description of the primary user.";
    };

    uid = lib.mkOption {
      type = lib.types.int;
      default = 1000;
      description = "UID of the primary user.";
    };

    home = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Home directory; defaults to /home/<name>.";
    };

    shell = lib.mkOption {
      type = lib.types.str;
      default = "${pkgs.fish}/bin/fish";
      description = "Login shell.";
    };

    passwordFile = lib.mkOption {
      type = lib.types.str;
      default = "/run/agenix/user-password";
      description = "File with the hashed password (decrypted by agenix in stage 2).";
    };

    extraGroups = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "wheel"
        "video"
        "render"
        "input"
        "audio"
        "networkmanager"
        "seat"
      ];
      description = "Groups of the primary user.";
    };
  };

  config = {
    users.users.${cfg.name} = {
      isNormalUser = true;
      autoSubIdRange = true;
      uid = cfg.uid;
      home = if cfg.home != "" then cfg.home else "/home/${cfg.name}";
      shell = cfg.shell;
      passwordFile = cfg.passwordFile;
      description = cfg.description;
      extraGroups = cfg.extraGroups;
    };
  };
}
