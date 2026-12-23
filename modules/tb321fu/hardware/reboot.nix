# 通过内核 reboot reason 进入 fastboot/EDL；由启动参数触发。
{ lib, pkgs, ... }:
let
  rebootArg = pkgs.writeCBin "tb321fu-reboot-arg" ''
    #include <linux/reboot.h>
    #include <sys/reboot.h>
    #include <sys/syscall.h>
    #include <unistd.h>
    int main(int argc, char **argv) {
      if (argc != 2) return 1;
      sync();
      return syscall(SYS_reboot, LINUX_REBOOT_MAGIC1, LINUX_REBOOT_MAGIC2,
        LINUX_REBOOT_CMD_RESTART2, argv[1]);
    }
  '';

  mk =
    flag: argument:
    pkgs.writeShellScript "tb321fu-reboot-${flag}" ''
      grep -q 'tb321fu.reboot=${flag}' /proc/cmdline || exit 0
      exec ${rebootArg} ${argument}
    '';
in
{
  dinit.services.tb321fu-reboot-fastboot = {
    type = "scripted";
    command = mk "fastboot" "bootloader";
    depends-on = [ "local-fs" ];
    restart = false;
  };

  dinit.services.tb321fu-reboot-edl = {
    type = "scripted";
    command = mk "edl" "edl";
    depends-on = [ "local-fs" ];
    restart = false;
  };
}
