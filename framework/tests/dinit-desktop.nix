# dinit boot with the desktop session stack (seatd + polkit + greetd)
{
  name = "dinit-desktop";

  testScript = builtins.readFile ./dinit-desktop.py;

  nodes.machine =
    { config, pkgs, ... }:
    {
      dinit.enable = true;

      services.mdevd.enable = true;
      services.dbus.enable = true;
      services.polkit.enable = true;
      services.seatd.enable = true;
      services.accounts-daemon.enable = true;
      services.greetd.enable = true;
      # use greetd's simple terminal greeter in the VM
      services.greetd.settings.default_session.command = "${pkgs.greetd}/bin/agreety --cmd /bin/sh";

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
          "polkitd"
          "seatd"
          "greetd"
        ];
        restart = false;
      };
    };
}
