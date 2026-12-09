# 用户模块：go-musicfox。它的配置文件是 config.toml（嵌套 TOML），不是 ini。
{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.go-musicfox
  ];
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
