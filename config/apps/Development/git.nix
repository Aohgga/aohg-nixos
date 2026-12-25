{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [ git ];
  aohg.persistence.home.files = [
    { file = ".gitconfig"; method = "symlink"; }
  ];
}
