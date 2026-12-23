{ ... }:
{
  imports = [
    ./boot-hardware.nix
    ./graphics.nix
    ./audio.nix
    ./bluetooth.nix
    ./power.nix
    ./lact.nix
    ./virtualbox.nix
    ./reims-vgpu.nix
  ];

  aohg.services.hwclock.enable = true;
}
