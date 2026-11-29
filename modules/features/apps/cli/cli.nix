{ den, ... }:
{
  den.aspects.cli = {
    homeManager = { osConfig, pkgs, ... }: {
      home.persistence."${osConfig.local.persistence.homeRoot}".directories = [
        ".android"
        ".config/btop"
        ".local/share/umu"
      ];
      home.packages = with pkgs; [
        android-tools
        app2unit
        bluetui
        btop
        fastfetch
        fetch
        glow
        jq
        nvtopPackages.full
        resources
        tree
        wev
        wget
        wiremix
      ];
    };
  };
}
