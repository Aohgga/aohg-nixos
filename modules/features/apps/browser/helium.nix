{ inputs, den, ... }:
{
  flake-file.inputs.helium-flake = {
    url = "github:oxcl/nix-flake-helium-browser";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  den.aspects.helium = {
    homeManager = { osConfig, ... }: {
      imports = [ inputs.helium-flake.homeModules.default ];
      programs.helium.enable = true;

      home.persistence."${osConfig.local.persistence.homeRoot}".directories = [
        ".config/net.imput.helium"
      ];
    };
  };
}
