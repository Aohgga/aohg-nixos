{ pkgs, ... }:
{
  aohg.packages = [
    (pkgs.yazi.override {
      _7zz = pkgs._7zz-rar;
    })
  ];

  aohg.persistence.home.directories = [
    ".config/yazi"
    ".local/state/yazi"
  ];
}
