{ den, ... }:
{
  den.aspects.MechBluetooth = {
    nixos = {
      hardware.bluetooth.enable = true;
      local.persistence.system.directories = [ "/var/lib/bluetooth" ];
    };
  };
}
