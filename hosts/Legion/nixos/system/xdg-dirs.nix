# Legion 的 home 是 tmpfs，XDG 目录用符号链接指到数据盘 /data，每次开机重建。
# 原来由 home-manager 的 home.file + mkOutOfStoreSymlink 完成，现在用 tmpfiles。
{ config, ... }:
let
  home = config.users.users.${config.local.primaryUser.name}.home;
in
{
  systemd.tmpfiles.rules = [
    "L+ ${home}/.local/share/backgrounds - - - - /data/wallpapers"
    "L+ ${home}/Documents - - - - /data/Documents"
    "L+ ${home}/Downloads - - - - /data/Downloads"
    "L+ ${home}/Games - - - - /data/Games"
    "L+ ${home}/Music - - - - /data/Music"
    "L+ ${home}/Pictures - - - - /data/Pictures"
    "L+ ${home}/Videos - - - - /data/Videos"
    "L+ ${home}/data - - - - /data"
  ];
}
