{ den, ... }:
{
  den.aspects.editor = {
    homeManager = { osConfig, pkgs, ... }: {
      home.persistence."${osConfig.local.persistence.homeRoot}" = {
        directories = [
          ".config/nvim"
          ".config/zed"
          ".local/share/nvim"
          ".local/share/zed"
          ".local/state/nvim"
        ];
        files = [
          {
            file = ".gitconfig";
            method = "symlink";
          }
        ];
      };
      home.packages = with pkgs; [
        git
        nil
        nixd
        nixfmt
        statix
      ];
      programs.neovim = {
        enable = true;
        extraPackages = with pkgs; [
          gcc
        ];
        sideloadInitLua = true;
      };
      programs.zed-editor.enable = true;
    };
  };
}
