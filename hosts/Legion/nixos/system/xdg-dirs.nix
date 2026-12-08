# Legion 主机：XDG 用户目录指向 /data（tmpfs home 下的符号链接）。
{ ... }:
{
  dinit.tasks.legion-xdg-dirs = {
    command = ''
      home=/home/aohg
      for d in Documents Downloads Games Music Pictures Videos; do
        rm -rf "$home/$d"
        ln -sfn "/data/$d" "$home/$d"
      done
      rm -rf "$home/data"
      ln -sfn /data "$home/data"
      mkdir -p "$home/.local/share"
      rm -rf "$home/.local/share/backgrounds"
      ln -sfn /data/wallpapers "$home/.local/share/backgrounds"
      chown -h aohg:users "$home/Documents" "$home/Downloads" "$home/Games" "$home/Music" \
        "$home/Pictures" "$home/Videos" "$home/data" "$home/.local/share/backgrounds" || true
    '';
    depends-on = [ "local-fs" ];
    "log-type" = "buffer";
  };
}
