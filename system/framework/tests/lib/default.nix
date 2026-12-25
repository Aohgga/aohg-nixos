# the framework test driver library
#
# provides mkTest function for creating VM-based tests.
# uses the NixOS test driver with the framework's test extensions.
{
  pkgs,
  lib,
}:
let
  frameworkModules = import ../../modules;

  # build the nixos test driver with FinitMachine class
  testDriver = import ./driver.nix { inherit pkgs; };

  # evaluate a the framework VM configuration
  mkVm =
    nodes: name: nodeConfig:
    lib.evalModules {
      specialArgs = {
        inherit nodes;
        modules = import ../../modules;
        aohgInit = "dinit";
      };
      modules = [
        ./testing.nix
        ../../modules/virtualisation/qemu.nix
        ../../../../modules/programs/dconf
        ../../../../modules/programs/fish
        ../../../../modules/programs/fuse
        ../../../../modules/services/desktops/gnome/gnome-keyring.nix
        ../../../../modules/programs/ifupdown-ng
        ../../../../modules/services/desktops/pipewire/pipewire.nix
        ../../../../modules/system/boot/plymouth.nix
        ../../../../modules/security/sudo.nix
        ../../../../modules/programs/xinit
        ../../../../modules/programs/xorg
        ../../../../modules/services/accounts-daemon
        ../../../../modules/services/bluetooth
        ../../../../modules/services/chronyd
        ../../../../modules/services/dhcpcd
        ../../../../modules/services/getty
        ../../../../modules/services/dinit-health
        ../../../../modules/services/greetd
        ../../../../modules/services/gvfs
        ../../../../modules/services/iwd
        ../../../../modules/services/lact
        ../../../../modules/services/mihomo
        ../../../../modules/services/networkmanager
        ../../../../modules/services/nftables
        ../../../../modules/services/openssh
        ../../../../modules/security/polkit.nix
        ../../../../modules/services/power-profiles-daemon
        ../../../../modules/security/rtkit.nix
        ../../../../modules/services/scx-loader
        ../../../../modules/services/smartd
        ../../../../modules/services/udisks2
        ../../../../modules/services/upower
        ../../../../modules/services/xserver
        ../../../../modules/config/zram.nix
        nodeConfig
        {
          nixpkgs.pkgs = pkgs;

          # tmpfs root - /nix/store is mounted via 9p from host
          fileSystems."/" = {
            device = "tmpfs";
            fsType = "tmpfs";
            options = [ "mode=755" ];
          };

          networking.hostName = name;

          testing.enable = true;
          dinit.initrd.enable = true;

          virtualisation.qemu.package = pkgs.qemu_test;
        }
      ]
      ++ lib.attrValues frameworkModules;
    };

  # create a vm start script compatible with nixos test driver
  mkVmScript =
    name: config:
    let
      qemuArgs = config.virtualisation.qemu.argv;
      vlan = config.testing.network.vlan;
      mac = config.testing.network.mac;
    in
    pkgs.writeShellScript "run-${name}-vm" ''
      set -e

      if [ -n "$TMPDIR" ]; then
        mkdir -p "$TMPDIR"
        cd "$TMPDIR"
      fi

      if [ -n "$SHARED_DIR" ]; then
        mkdir -p "$SHARED_DIR"
      fi

      exec ${lib.escapeShellArgs qemuArgs} \
        -name "${name}" \
        -device "virtio-net-pci,netdev=vlan${toString vlan},mac=${mac}" \
        -netdev "vde,id=vlan${toString vlan},sock=$TMPDIR/../vde${toString vlan}.ctl" \
        "$@"
    '';

  # create the vm derivation with start script
  mkVmDerivation =
    name: config:
    pkgs.runCommand "dinit-vm-${name}"
      {
        preferLocalBuild = true;
        meta.mainProgram = "run-${name}-vm";
      }
      ''
        mkdir -p $out/bin
        ln -s ${config.system.topLevel} $out/system
        ln -s ${mkVmScript name config} $out/bin/run-${name}-vm
      '';
in
{
  inherit testDriver pkgs lib;

  mkTest =
    {
      name,
      nodes,
      testScript,
      extraDriverArgs ? [ ],
      ...
    }:
    let
      # evaluate all node configurations
      evaluatedNodes = lib.mapAttrs (mkVm evaluatedNodes) nodes;

      # create vm derivations
      vms = lib.mapAttrs (nodeName: nodeEval: mkVmDerivation nodeName nodeEval.config) evaluatedNodes;

      # get unique vlans
      vlans = lib.unique (
        lib.mapAttrsToList (_: nodeEval: nodeEval.config.testing.network.vlan) evaluatedNodes
      );

      # generate python test script
      testScriptString =
        if builtins.isFunction testScript then testScript { nodes = evaluatedNodes; } else testScript;

      pythonTestScript = pkgs.writeText "test-${name}.py" testScriptString;

      # generate driver configuration JSON
      driverConfiguration = {
        vms = lib.mapAttrs (nodeName: vm: {
          name = nodeName;
          start_script = "${vm}/bin/run-${nodeName}-vm";
        }) vms;
        containers = { };
        inherit vlans;
        global_timeout = 3600;
        enable_ssh_backdoor = false;
        test_script = pythonTestScript;
      };

      driverConfigurationFile = pkgs.writers.writeJSON "dinit-driver-configuration-${name}.json" driverConfiguration;

      # build the test driver wrapper
      driver =
        pkgs.runCommand "dinit-test-driver-${name}"
          {
            nativeBuildInputs = [ pkgs.makeWrapper ];
            buildInputs = [ testDriver ];
            passthru = {
              inherit vms evaluatedNodes;
              nodes = evaluatedNodes;
            };
            meta.mainProgram = "dinit-test-driver";
          }
          ''
            mkdir -p $out/bin
            makeWrapper ${testDriver}/bin/nixos-test-driver $out/bin/dinit-test-driver \
              --add-flags "--config ${driverConfigurationFile}" \
              ${lib.escapeShellArgs (
                lib.concatMap (arg: [
                  "--add-flags"
                  arg
                ]) extraDriverArgs
              )}
          '';

      # run the test - vde switches are managed by the test driver's vlan.py
      test =
        pkgs.runCommand "dinit-test-${name}"
          {
            requiredSystemFeatures = [ "kvm" ];
            nativeBuildInputs = [ pkgs.vde2 ];
            passthru = {
              inherit driver vms;
              driverInteractive = driver;
            };
          }
          ''
            mkdir -p $out
            export LOGFILE=/dev/null
            ${driver}/bin/dinit-test-driver -o $out
          '';
    in
    test;
}
