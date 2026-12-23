# 共享主用户接口：所有模块只依赖 aohg.user.*，具体 users.users 实现由本模块提供。
{
  config,
  lib,
  pkgs,
  ...
}:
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
      description = "GECOS description.";
    };
    uid = lib.mkOption {
      type = lib.types.int;
      default = 1000;
      description = "Primary user uid.";
    };
    home = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Home directory; empty means /home/<name>.";
    };
    shell = lib.mkOption {
      type = lib.types.str;
      default = "${pkgs.fish}/bin/fish";
      description = "Login shell.";
    };
    passwordFile = lib.mkOption {
      type = lib.types.str;
      default = "/run/agenix/user-password";
      description = "File containing the hashed password.";
    };
    extraGroups = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra groups; init backends add their base groups.";
    };
    packages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Packages installed in the primary user's profile.";
    };
  };

  config = {
    users.users.${config.aohg.user.name} = {
      isNormalUser = true;
      autoSubIdRange = true;
      uid = config.aohg.user.uid;
      home =
        if config.aohg.user.home != "" then config.aohg.user.home else "/home/${config.aohg.user.name}";
      passwordFile = config.aohg.user.passwordFile;
      shell = config.aohg.user.shell;
      description = config.aohg.user.description;
      extraGroups = lib.unique (
        [
          "wheel"
          "video"
          "render"
          "input"
          "audio"
          "networkmanager"
          "seat"
        ]
        ++ config.aohg.user.extraGroups
      );
      packages = config.aohg.user.packages;
    };
  };
}
