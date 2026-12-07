# Mech 中无需额外配置的应用包。
# 该 nixpkgs 版本固定中没有 helium（aohg-nixos 用的是更新的版本），
# 合并过来的应用（jellyfin-mpv-shim、splayer-next、reims-ctl）放在
# hosts/Mech/nixos/apps/ 下。
{ ... }:
{
  environment.systemPackages = [ ];
}
