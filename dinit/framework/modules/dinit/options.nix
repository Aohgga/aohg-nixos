# dinit 框架的选项定义。
{ lib, pkgs, ... }:
let
  # cgroup values are interpolated into the stage-2 script; reject shell
  # metacharacters at build time.  Kernel-format numbers/suffixes and systemd
  # style percentages are allowed (e.g. "4G", "50%", "max").
  cgroupValueType = lib.types.strMatching "[A-Za-z0-9_.%+-]+";
  cgroupIoValueType = lib.types.strMatching "[A-Za-z0-9 _.,:=%+-]+";
in
{
  options.dinit = {
    enable = lib.mkEnableOption "dinit as stage-2 init";

    initrd = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Replace the stock initramfs with a scripted stage 1 that
          only mounts the root filesystem and switch_roots into dinit.
        '';
      };

      plymouth = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Start plymouthd from the scripted stage 1 so the boot splash covers
          the whole boot, not just stage 2.  The daemon is carried across
          switch_root through a moved /run and is quit in stage 2 right before
          the display manager takes the DRM device.  Requires
          `programs.plymouth.enable`.
        '';
      };

      wipeSubvolumes = lib.mkOption {
        type = lib.types.listOf (
          lib.types.submodule {
            options = {
              device = lib.mkOption {
                type = lib.types.str;
                description = "Block device holding the btrfs subvolume.";
              };
              subvolume = lib.mkOption {
                type = lib.types.str;
                description = "Subvolume that is renamed away and recreated.";
              };
              oldDir = lib.mkOption {
                type = lib.types.str;
                default = "old_roots";
                description = "Directory (inside the btrfs root) that keeps the renamed subvolumes.";
              };
              mountDir = lib.mkOption {
                type = lib.types.str;
                default = "/btrfs_wipe";
                description = "Temporary mount point used by the initrd.";
              };
            };
          }
        );
        default = [ ];
        description = ''
          btrfs subvolumes that are reset before the root filesystem is
          mounted (btrfs-wipe / impermanence style): the old subvolume is
          renamed into {option}`oldDir` with a timestamp, entries older than 14
          days are deleted, and a fresh empty subvolume is created.
        '';
      };

      bindFiles = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = ''
          Mount points of bind-mounted files whose source must be treated as a
          regular file even when it does not exist yet.  Without this, the
          initrd creates a directory at the source and target.  Persistence
          modules that bind individual files should add those targets here.
        '';
      };
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.dinit;
      description = "dinit package to run as PID 1.";
    };

    stage2PreActivation = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = ''
        Shell commands injected into stage 2 before activation.  Needed for
        things activation consumes, such as the hashed user password.
      '';
    };

    stage2Commands = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = ''
        Shell commands injected into stage 2 after activation and before dinit
        starts.  Useful for profile-specific setup such as bind-mounting
        persistent home directories onto a tmpfs /home.
      '';
    };

    services = lib.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
      default = { };
      description = ''
        dinit-service(5) settings, keyed by service name.  List values are
        rendered as repeated `key: value` lines.  `enable = false` keeps the
        service file but leaves it out of boot.d.
      '';
    };

    tasks = lib.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
      default = { };
      description = ''
        One-shot tasks rendered as scripted dinit services (e.g. sysctl,
        modprobe, tmpfiles).  Only {option}`dinit.services` settings are
        honoured; extra attributes are ignored.
      '';
    };

    deviceWaits = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = ''
        Device paths, keyed by name.  Each one produces a
        `device-wait-<name>` scripted service that blocks until the device
        node exists; other services can `depends-on` it.  This is the
        simplified Chimera `device@` equivalent: static devices that exist by
        the time the service manager starts.
      '';
    };

    taskGroups = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      default = { };
      description = ''
        Merge several one-shot tasks into one scripted service per group
        (Chimera/KaOS style `rcboot`): the members' commands run in order in a
        single dinit service instead of one service each.
      '';
    };

    tmpfiles.rules = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Lines for {file}`/etc/tmpfiles.d/dinit.conf`.
      '';
    };

    environment = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = ''
        Extra variables written to {file}`/etc/dinit/environment`, inherited by
        every system service.
      '';
    };

    ttys = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        freeformType = lib.types.attrsOf lib.types.anything;
      });
      default = { };
      description = ''
        Declarative virtual-terminal descriptions.  Kept so modules that
        describe VTs keep evaluating; dinit's getty service uses
        {option}`services.getty`.
      '';
    };

    legacy = {
      services = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          freeformType = lib.types.attrsOf lib.types.anything;
        });
        default = { };
        description = ''
          Unported service-manager definitions carried over from the framework.  They
          are deliberately inert: the services the system actually runs are
          declared in {option}`dinit.services`.
        '';
      };
      run = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          freeformType = lib.types.attrsOf lib.types.anything;
        });
        default = { };
        description = "Inert, see {option}`dinit.legacy.services`.";
      };
      settings = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = { };
        description = "Inert, see {option}`dinit.legacy.services`.";
      };
      readiness = lib.mkOption {
        type = lib.types.anything;
        default = null;
        description = "Inert, see {option}`dinit.legacy.services`.";
      };
      runlevel = lib.mkOption {
        type = lib.types.anything;
        default = null;
        description = "Inert, see {option}`dinit.legacy.services`.";
      };
    };

    failOnLegacyServices = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Fail the build when a module still contributes an inert
        `dinit.legacy.services` entry.  Host configurations set this so a
        forgotten systemd-style definition cannot silently do nothing.
      '';
    };

    cgroups = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          memoryMax = lib.mkOption {
            type = lib.types.nullOr cgroupValueType;
            default = null;
            description = "MemoryMax：memory.max 值（如 \"2G\"）。";
          };
          memoryHigh = lib.mkOption {
            type = lib.types.nullOr cgroupValueType;
            default = null;
            description = "MemoryHigh：memory.high，软限制。";
          };
          memoryLow = lib.mkOption {
            type = lib.types.nullOr cgroupValueType;
            default = null;
            description = "MemoryLow：memory.low，保护值。";
          };
          memoryMin = lib.mkOption {
            type = lib.types.nullOr cgroupValueType;
            default = null;
            description = "MemoryMin：memory.min，硬保护。";
          };
          memorySwapMax = lib.mkOption {
            type = lib.types.nullOr cgroupValueType;
            default = null;
            description = "MemorySwapMax：memory.swap.max。";
          };
          cpuQuota = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
            description = "CPUQuota：百分比（100 = 1 核），写成 cpu.max \"quota 100000\"。";
          };
          cpuWeight = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
            description = "CPUWeight：cpu.weight（1-10000，默认 100）。";
          };
          pidsMax = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
            description = "TasksMax：pids.max 值。";
          };
          ioWeight = lib.mkOption {
            type = lib.types.nullOr lib.types.int;
            default = null;
            description = "IOWeight：io.weight。";
          };
          ioMax = lib.mkOption {
            type = lib.types.nullOr cgroupIoValueType;
            default = null;
            description = "IOReadBandwidthMax 等：io.max，原样写入（如 \"8:0 rbps=104857600\"）。";
          };
          oomGroup = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "OOMPolicy：memory.oom.group，超内存时整组一起杀。";
          };
        };
      });
      default = { };
      description = "cgroup v2 资源限制，键是相对 /sys/fs/cgroup 的路径（如 system/sshd）。字段对应 systemd 的 MemoryMax/MemoryHigh/MemoryLow/MemoryMin/MemorySwapMax/CPUQuota/CPUWeight/TasksMax/IOWeight/IOReadBandwidthMax/OOMPolicy；stage 2 在 dinit 启动前建树并写入。";
    };

    logDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Directory for persistent per-service log files.  When set, the
        system manager logs every service that does not set its own `logfile`
        to `''${logDir}/''${service}.log` (and its own messages to
        `''${logDir}/dinit.log`) instead of keeping them in the in-memory
        buffer, where they would be lost on reboot.
      '';
    };

    userLogDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Like {option}`dinit.logDir`, but for the per-user manager.  The
        directory must be writable by the user.
      '';
    };
  };
}
