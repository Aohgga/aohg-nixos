# per-user dinit instance via turnstiled, with a session dbus service
{
  name = "dinit-user";

  testScript = builtins.readFile ./dinit-user.py;

  nodes.machine =
    { config, pkgs, ... }:
    {
      dinit.enable = true;

      services.dbus.enable = true;
      services.polkit.enable = true;
      services.seatd.enable = true;

      # stub package: only the files the module references
      dinit.umbriel.enable = true;
      dinit.umbriel.package = pkgs.runCommand "umbriel-stub" { } ''
        mkdir -p $out/bin $out/share/wayland-sessions
        printf '#!/bin/sh\nexit 0\n' > $out/bin/umbriel
        printf '#!/bin/sh\nexit 0\n' > $out/bin/start-umbriel
        chmod +x $out/bin/umbriel $out/bin/start-umbriel
        touch $out/share/wayland-sessions/umbriel.desktop
      '';

      users.users.aohg = {
        isNormalUser = true;
        uid = 1000;
        group = "users";
        home = "/home/aohg";
        shell = "/bin/sh";
        extraGroups = [
          "wheel"
          "seat"
        ];
      };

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
          "turnstiled"
        ];
        restart = false;
      };
    };
}
