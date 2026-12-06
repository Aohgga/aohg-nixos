{ config, pkgs, ... }:
{
  age.secrets."musicfox-cookie" = {
    file = ../../../secrets/musicfox-cookie.age;
    owner = config.aohg.primaryUser.name;
    mode = "0400";
  };

  # go-musicfox 刷新 token 失败时会删掉自己的 cookie 再退回游客；MUSICFOX_COOKIE
  # 是唯一不经过那个文件的登录入口，重新扫码后要同步更新这份密文。
  aohg.packages = [
    (pkgs.writeShellScriptBin "musicfox" ''
      if [ -r ${config.age.secrets."musicfox-cookie".path} ]; then
        MUSICFOX_COOKIE="$(cat ${config.age.secrets."musicfox-cookie".path})"
        export MUSICFOX_COOKIE
      fi
      exec ${pkgs.go-musicfox}/bin/musicfox "$@"
    '')
  ];

  aohg.persistence.home.directories = [
    ".config/go-musicfox"
    ".local/share/go-musicfox"
    ".local/state/go-musicfox"
  ];
}
