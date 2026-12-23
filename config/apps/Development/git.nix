{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [ git ];
  aohg.persistence.home.files = [ ".gitconfig" ];
}
