# Mech 应用：SPlayer-Next（包与 aohg.home 配置）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.splayer-next ];

  # TODO：等 btrfs-wipe/persistence 层移植过来后，
  # 再用 aohg.persistence 持久化家目录（.config/SPlayer-Next）。
  aohg.home.users.aohg.files.".config/SPlayer-Next/.keep".text = "";
    aohg.persistence.home.directories = [
      ".config/SPlayer-Next"
    ];
}
