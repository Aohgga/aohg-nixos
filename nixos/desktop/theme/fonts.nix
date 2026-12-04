{ pkgs, ... }:
{
  fonts = {
    enableDefaultPackages = false;
    packages = with pkgs; [
      inter
      maple-mono.NL-NF-CN-unhinted
      nerd-fonts.zed-mono
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
      unifontexmono
      wqy-bitmap-song
    ];
    fontconfig = {
      enable = true;
      hinting.enable = false;
      subpixel = {
        rgba = "rgb";
        lcdfilter = "default";
      };
      allowBitmaps = true;
      useEmbeddedBitmaps = true;
    };
  };

  aohg.persistence.home.directories = [
    ".cache/fontconfig"
    ".config/fontconfig"
    ".local/share/fonts"
  ];
}
