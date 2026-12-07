# Legion 主机：system/misc.nix
{ ... }:
{
  # XDG 目录是主机特定的 home 符号链接；它们属于 hjem
  # activation（一个合并的服务），而不是单独的 dinit 服务。
  dinit.hjemCommands = ''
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
  '';


  # 原生 dinit agenix：pre-activation 钩子已经解密了
  # user-password；其余密钥需要 aohg 用户存在。
}
