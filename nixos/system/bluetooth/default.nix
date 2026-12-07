# Legion 主机：services/bluetooth.nix
{ pkgs, ... }:
{
  services.bluetooth.enable = true;

  dinit.services.bluetoothd = {
    type = "process";
    command = "${pkgs.bluez}/libexec/bluetooth/bluetoothd -f /etc/bluetooth/main.conf";
    depends-on = [ "dbusd" ];
    waits-for = [
      "udev-settle"
      "local-fs"
    ];
    restart = true;
    "restart-delay" = 1;
    "log-type" = "buffer";
  };
}
