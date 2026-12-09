{ pkgs, ... }:
{
  aohg.packages = with pkgs; [
    (mpv.override {
      scripts = [
        bilibili-mpv
        mpvScripts.modernz
      ];
    })
    mpv-handler
  ];

  aohg.persistence.home.directories = [
    ".config/mpv"
    ".config/mpv-handler"
    ".local/state/mpv"
  ];
}
