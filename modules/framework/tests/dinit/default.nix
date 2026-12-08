# boot the framework with dinit as PID 1
#
# stage 1 is the scripted initramfs from modules/dinit/initrd.nix; it mounts
# the root filesystem and switch_roots into $systemConfig/init, which runs the
# the framework activation and then execs dinit.  all runtime services here are native
# dinit services.
{
  name = "dinit";

  testScript = builtins.readFile ./test.py;

  nodes.machine =
    { config, pkgs, ... }:
    {
      dinit.enable = true;

      # native core services
      services.mdevd.enable = true;
      services.dbus.enable = true;
      services.getty.enable = true;
      # the test console is the serial port; this also proves agetty works
      services.getty.ttys = [ "ttyS0" ];

      # reuse the test-driver backdoor script, but run it as a dinit process
      # service instead of a finit service.
      dinit.services.backdoor = {
        type = "process";
        command = config.dinit.legacy.services.backdoor.command;
        restart = false;
      };

      # a oneshot to prove boot.d ordering: it must run after the core
      # services reached "started".
      dinit.services.boot-msg = {
        type = "scripted";
        command = pkgs.writeShellScript "dinit-boot-msg" ''
          echo "dinit: boot service tree is up" > /dev/console
          echo up > /run/boot-msg
        '';
        depends-on = [
          "backdoor"
          "dbusd"
          "mdevd"
          "getty-ttyS0"
        ];
        restart = false;
      };
    };
}
