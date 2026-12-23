{ pkgs, lib, ... }:
{
  imports = [
    ./etc
    ./path
    ./shells
  ];

  config = {
    environment.etc."nsswitch.conf".text = ''
      # /etc/nsswitch.conf
      #
      # Example configuration of GNU Name Service Switch functionality.
      # If you have the `glibc-doc-reference' and `info' packages installed, try:
      # `info libc "Name Service Switch"' for information about this file.

      passwd:         files
      group:          files
      shadow:         files
      gshadow:        files

      hosts:          files dns
      networks:       files

      protocols:      db files
      services:       db files
      ethers:         db files
      rpc:            db files

      netgroup:       nis
    '';

    # This system is NixOS built with dinit as the service manager; present a
    # normal NixOS identity to fastfetch, neofetch, and anything reading
    # os-release.
    environment.etc.os-release.text = ''
      ANSI_COLOR="0;38;2;126;186;228"
      BUG_REPORT_URL="https://github.com/NixOS/nixpkgs/issues"
      DEFAULT_HOSTNAME=nixos
      DOCUMENTATION_URL="https://nixos.org/learn.html"
      HOME_URL="https://nixos.org/"
      ID=nixos
      LOGO="nix-snowflake"
      NAME=NixOS
      PRETTY_NAME="NixOS ${pkgs.lib.trivial.release} (${pkgs.lib.trivial.codeName})"
      SUPPORT_URL="https://nixos.org/community.html"
      VENDOR_NAME=NixOS
      VENDOR_URL="https://nixos.org/"
      VERSION="${pkgs.lib.trivial.release} (${pkgs.lib.trivial.codeName})"
      VERSION_CODENAME=${lib.toLower pkgs.lib.trivial.codeName}
      VERSION_ID="${pkgs.lib.trivial.release}"
    '';
  };
}
