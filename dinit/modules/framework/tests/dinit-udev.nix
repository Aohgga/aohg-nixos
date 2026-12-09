# same dinit boot, but with udev instead of mdevd as the device manager
{
  name = "dinit-udev";

  testScript = builtins.readFile ./dinit-udev.py;

  nodes.machine =
    { config, pkgs, ... }:
    {
      dinit.enable = true;

      services.udev.enable = true;
      services.dbus.enable = true;
      services.getty.enable = true;
      services.getty.ttys = [ "ttyS0" ];

      dinit.services.backdoor = {
        type = "process";
        command = config.dinit.legacy.services.backdoor.command;
        restart = false;
      };

      dinit.services.boot-msg = {
        type = "scripted";
        command = pkgs.writeShellScript "dinit-boot-msg" ''
          echo "dinit: boot service tree is up" > /dev/console
          echo up > /run/boot-msg
        '';
        depends-on = [
          "backdoor"
          "dbusd"
          "udevd"
          "getty-ttyS0"
        ];
        restart = false;
      };
    };
}
