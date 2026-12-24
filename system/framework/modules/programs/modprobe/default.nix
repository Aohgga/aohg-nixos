# 官方 boot.modprobeConfig / boot.blacklistedKernelModules /
# boot.extraModprobeConfig 模块的 dinit 版。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  attrNamesToTrue = lib.types.coercedTo (lib.types.listOf lib.types.str) (
    enabledList: lib.genAttrs enabledList (_attrName: true)
  ) (lib.types.attrsOf lib.types.bool);
in
{
  options.boot.modprobeConfig.enable = lib.mkEnableOption "modprobe config" // {
    default = true;
  };

  options.boot.modprobeConfig.useUbuntuModuleBlacklist =
    lib.mkEnableOption "Ubuntu distro's module blacklist" // {
      default = true;
    };

  options.boot.blacklistedKernelModules = lib.mkOption {
    type = attrNamesToTrue;
    default = { };
    example = [
      "cirrusfb"
      "i2c_piix4"
    ];
    description = ''
      Set of names of kernel modules that should not be loaded
      automatically by the hardware probing code.
    '';
    apply = mods: lib.attrNames (lib.filterAttrs (_: v: v) mods);
  };

  options.boot.extraModprobeConfig = lib.mkOption {
    default = "";
    example = ''
      options parport_pc io=0x378 irq=7 dma=1
    '';
    description = ''
      Any additional configuration to be appended to the generated
      modprobe.conf.
    '';
    type = lib.types.lines;
  };

  config = lib.mkIf config.boot.modprobeConfig.enable {
    environment.etc."modprobe.d/ubuntu.conf" = lib.mkIf config.boot.modprobeConfig.useUbuntuModuleBlacklist {
      source = "${pkgs.kmod-blacklist-ubuntu}/modprobe.conf";
    };

    environment.etc."modprobe.d/nixos.conf".text = ''
      ${lib.flip lib.concatMapStrings config.boot.blacklistedKernelModules (name: ''
        blacklist ${name}
      '')}
      ${config.boot.extraModprobeConfig}
    '';
    environment.etc."modprobe.d/debian.conf".source = pkgs.kmod-debian-aliases;
    environment.etc."modprobe.d/systemd.conf".source =
      "${pkgs.systemd}/lib/modprobe.d/systemd.conf";

    environment.systemPackages = [ pkgs.kmod ];

    system.activation.scripts.modprobe = ''
      # Allow the kernel to find our wrapped modprobe.
      echo ${pkgs.kmod}/bin/modprobe > /proc/sys/kernel/modprobe
    '';

    dinit.tasks.modprobe = {
      command = pkgs.writeShellScript "load-kernel-modules" ''
        ${lib.getExe' pkgs.kmod "modprobe"} -a ${lib.escapeShellArgs config.boot.kernelModules}
      '';
      runlevel = "S12345789";
      remain-after-exit = true;
    };
  };
}
