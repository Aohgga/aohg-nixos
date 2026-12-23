{ ... }:
{
  imports = [
    ./audio.nix
    ./bluetooth.nix
    ./power.nix
    ./udev.nix
    ./boot-hardware.nix
    ./graphics.nix
  ];

  aohg.services.hwclock.enable = true;
}
