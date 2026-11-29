{ den, ... }:
{
  den.aspects.LegionBluetooth = {
    nixos = {
      hardware.bluetooth.enable = true;
      local.persistence.system.directories = [ "/var/lib/bluetooth" ];
    };
  };
}
