# per-user dinit instance via turnstiled, with a session dbus service
{
  name = "dinit-user";

  testScript = builtins.readFile ./dinit-user.py;

  nodes.machine =
    { config, pkgs, ... }:
    {
      dinit.enable = true;
      dinit.turnstile.enable = true;

      services.dbus.enable = true;
      security.polkit.enable = true;
      services.seatd.enable = true;

      users.users.tester = {
        isNormalUser = true;
        uid = 1000;
        group = "users";
        home = "/home/tester";
        shell = "/bin/sh";
        extraGroups = [
          "wheel"
          "seat"
        ];
      };

      dinit.services.boot-msg = {
        type = "scripted";
        command = pkgs.writeShellScript "dinit-boot-msg" ''
          echo "dinit: boot service tree is up" > /dev/console
          echo up > /run/boot-msg
        '';
        depends-on = [
          "backdoor"
          "turnstiled"
        ];
        restart = false;
      };
    };
}
