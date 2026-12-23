# Mech 应用：SPlayer-Next（包与 aohg.home 配置）。
{ pkgs, ... }:
{
  environment.systemPackages = [ pkgs.splayer-next ];

  aohg.home.files.".config/SPlayer-Next/.keep".text = "";
  aohg.persistence.home.directories = [
    ".config/SPlayer-Next"
  ];
}
