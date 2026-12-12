# 用户模块：go-musicfox。它的配置文件是 config.toml（嵌套 TOML），不是 ini。
{ aohgPkgs, pkgs, ... }:
let
  # go-musicfox 刷新 token 失败时会删掉自己的 cookie 再退回游客；
  # MUSICFOX_COOKIE 是唯一不经过那个文件的登录入口。密文由 agenix 解到
  # /run/agenix/musicfox-cookie（owner aohg），重新扫码后要同步更新密文。
  musicfox = pkgs.writeShellScriptBin "musicfox" ''
    if [ -r /run/agenix/musicfox-cookie ]; then
      MUSICFOX_COOKIE="$(cat /run/agenix/musicfox-cookie)"
      export MUSICFOX_COOKIE
    fi
    exec ${aohgPkgs.go-musicfox}/bin/musicfox "$@"
  '';
in
{
  environment.systemPackages = [ musicfox ];
  aohg.home.users.aohg = {
    xdg.config.files."go-musicfox/config.toml".source =
      (pkgs.formats.toml { }).generate "go-musicfox-config.toml" {
        main = {
          notification.enable = false;
          visualizer.enable = true;
        };
        player = {
          beep.gapless = true;
          engine = "auto";
          songLevel = "lossless";
        };
        reporter.netease.enable = false;
        startup.checkUpdate = false;
        theme.activeTheme = "Transparent";
      };
  };
  aohg.persistence.home.directories = [
    ".config/go-musicfox"
    ".local/share/go-musicfox"
    ".local/state/go-musicfox"
  ];
}
