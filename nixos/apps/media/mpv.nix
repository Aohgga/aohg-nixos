# mpv 的系统级配置目录是 /etc/mpv（nixpkgs 用 mesonOption sysconfdir=/etc），
# 用户配置 ~/.config/mpv 仍然覆盖它，所以这里只放两台机器共用的默认值。
# 内容放在 config/mpv/mpv.conf：jellyfin-mpv-shim 也要读同一份。
{
  environment.etc = {
    "mpv/mpv.conf".source = ../../../config/mpv/mpv.conf;

    # ModernZ 的官方中文语言包（extras/locale 里的 zh 部分）。
    # mpv 的 script-opts 也从系统配置目录读取，所以放这里同样生效。
    "mpv/script-opts/modernz-locale.json".source = ../../../config/modernz/modernz-locale.json;
  };
}
