{ pkgs, ... }:
{
  environment.systemPackages = [
    (pkgs.prismlauncher.override {
      jdks = [ pkgs.jdk25 ];
    })
  ];
  aohg.persistence.home.directories = [
    ".local/share/PrismLauncher"
  ];
}
