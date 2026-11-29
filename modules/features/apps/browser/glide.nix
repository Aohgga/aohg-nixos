{ inputs, den, ... }:
{
  flake-file.inputs.glide = {
    url = "github:glide-browser/glide.nix";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.home-manager.follows = "home-manager";
  };

  den.aspects.glide = {
    homeManager = { osConfig, ... }: {
      imports = [ inputs.glide.homeModules.default ];

      programs.glide-browser.enable = true;

      # home-manager 的包装用 MOZ_APP_DATA 把 profile 指到 ~/.config/glide，
      # Glide 自己的默认位置是 ~/.mozilla/glide；两处都持久化，免得 tmpfs 上丢配置。
      home.persistence."${osConfig.local.persistence.homeRoot}".directories = [
        ".config/glide"
        ".mozilla/glide"
      ];
    };
  };
}
