{ config, inputs, lib, pkgs, ... }:
{
  imports = [
    inputs.noctalia.nixosModules.default
    inputs.umbriel.nixosModules.default
  ];

  nix.settings = {
    substituters = [
      "https://noctalia.cachix.org"
      "https://umbriel.cachix.org"
    ];
    "trusted-public-keys" = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
      "umbriel.cachix.org-1:JfNq/2yg2S6D6z4Z2dVSZrZlDPQTKtexB6GAVLD98nw="
    ];
  };

  programs = {
    noctalia = {
      enable = true;
      systemd.enable = true;
    };
    umbriel = {
      enable = true;
    };
  };

  environment.systemPackages = with pkgs; [
    gcc
    python3
    playerctl
    coreutils
  ];

  aohg.persistence.home.directories =
    [
      ".cache/noctalia"
      ".config/noctalia"
      ".config/umbriel"
      ".local/state/noctalia"
    ]
    ++ lib.optionals (config.networking.hostName == "Mech") [
      ".local/share/backgrounds"
    ];

  aohg.primaryUser.extraGroups = [ "input" "video" ];
}
