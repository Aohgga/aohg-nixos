{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.nix;

  configType =
    let
      confAtom =
        with lib.types;
        nullOr (oneOf [
          bool
          int
          float
          str
          path
          package
        ])
        // {
          description = "Nix config atom (null, bool, int, float, str, path or package)";
        };
    in
    lib.types.attrsOf (lib.types.either confAtom (lib.types.listOf confAtom));

  configFile = (pkgs.formats.nixConf {
    package = cfg.package;
    version = cfg.package.version;
    inherit (cfg) checkAllErrors checkConfig extraOptions;
  }).generate "nix.conf" cfg.settings;
in
{
  options.nix = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to enable [nix](${pkgs.nix.meta.homepage}) as a system service.

        ::: {.warning}
        Disabling `nix` makes the system hard to modify and the Nix programs and configuration will not be made available by NixOS itself.
        :::
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.nix;
      defaultText = lib.literalExpression "pkgs.nix";
      description = ''
        The package to use for `nix`.
      '';
    };

    nrBuildUsers = lib.mkOption {
      type = lib.types.int;
      default = 8;
      description = ''
        Number of `nixbld` user accounts created to
        perform secure concurrent builds.  If you receive an error
        message saying that "all build users are currently in use",
        you should increase this value.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = configType;

        options = {
          max-jobs = lib.mkOption {
            type = with lib.types; either int (enum [ "auto" ]);
            default = "auto";
            example = 64;
            description = ''
              This option defines the maximum number of jobs that Nix will try to
              build in parallel. The default is auto, which means it will use all
              available logical cores. It is recommend to set it to the total
              number of logical cores in your system (e.g., 16 for two CPUs with 4
              cores each and hyper-threading).
            '';
          };

          auto-optimise-store = lib.mkOption {
            type = lib.types.bool;
            default = false;
            example = true;
            description = ''
              If set to true, Nix automatically detects files in the store that have
              identical contents, and replaces them with hard links to a single copy.
              This saves disk space. If set to false (the default), you can still run
              nix-store --optimise to get rid of duplicate files.
            '';
          };

          cores = lib.mkOption {
            type = lib.types.int;
            default = 0;
            example = 64;
            description = ''
              This option defines the maximum number of concurrent tasks during
              one build. It affects, e.g., -j option for make.
              The special value 0 means that the builder should use all
              available CPU cores in the system. Some builds may become
              non-deterministic with this option; use with care! Packages will
              only be affected if enableParallelBuilding is set for them.
            '';
          };

          sandbox = lib.mkOption {
            type = with lib.types; either bool (enum [ "relaxed" ]);
            default = true;
            description = ''
              If set, Nix will perform builds in a sandboxed environment that it
              will set up automatically for each build. This prevents impurities
              in builds by disallowing access to dependencies outside of the Nix
              store by using network and mount namespaces in a chroot environment.

              This is enabled by default even though it has a possible performance
              impact due to the initial setup time of a sandbox for each build. It
              doesn't affect derivation hashes, so changing this option will not
              trigger a rebuild of packages.

              When set to "relaxed", this option permits derivations that set
              `__noChroot = true;` to run outside of the sandboxed environment.
              Exercise caution when using this mode of operation! It is intended to
              be a quick hack when building with packages that are not easily setup
              to be built reproducibly.
            '';
          };

          substituters = lib.mkOption {
            type = with lib.types; listOf str;
            description = ''
              List of binary cache URLs used to obtain pre-built binaries
              of Nix packages.

              By default https://cache.nixos.org/ is added.
            '';
          };

          trusted-substituters = lib.mkOption {
            type = with lib.types; listOf str;
            default = [ ];
            example = [ "https://hydra.nixos.org/" ];
            description = ''
              List of binary cache URLs that non-root users can use (in
              addition to those specified using
              {option}`nix.settings.substituters`) by passing
              `--option binary-caches` to Nix commands.
            '';
          };

          require-sigs = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = ''
              If enabled (the default), Nix will only download binaries from binary caches if
              they are cryptographically signed with any of the keys listed in
              {option}`nix.settings.trusted-public-keys`. If disabled, signatures are neither
              required nor checked, so it's strongly recommended that you use only
              trustworthy caches and https to prevent man-in-the-middle attacks.
            '';
          };

          trusted-public-keys = lib.mkOption {
            type = with lib.types; listOf str;
            example = [ "hydra.nixos.org-1:CNHJZBh9K4tP3EKF6FkkgeVYsS3ohTl+oS0Qa8bezVs=" ];
            description = ''
              List of public keys used to sign binary caches. If
              {option}`nix.settings.trusted-public-keys` is enabled,
              then Nix will use a binary from a binary cache if and only
              if it is signed by *any* of the keys
              listed here. By default, only the key for
              `cache.nixos.org` is included.
            '';
          };

          trusted-users = lib.mkOption {
            type = with lib.types; listOf str;
            example = [
              "root"
              "alice"
              "@wheel"
            ];
            description = ''
              A list of names of users that have additional rights when
              connecting to the Nix daemon, such as the ability to specify
              additional binary caches, or to import unsigned NARs. You
              can also specify groups by prefixing them with
              `@`; for instance,
              `@wheel` means all users in the wheel
              group.
            '';
          };

          system-features = lib.mkOption {
            type = with lib.types; listOf str;
            description = ''
              The set of features supported by the machine. Derivations
              can express dependencies on system features through the
              `requiredSystemFeatures` attribute.
            '';
          };

          allowed-users = lib.mkOption {
            type = with lib.types; listOf str;
            default = [ "*" ];
            example = [
              "@wheel"
              "@builders"
              "alice"
              "bob"
            ];
            description = ''
              A list of names of users (separated by whitespace) that are
              allowed to connect to the Nix daemon. As with
              {option}`nix.settings.trusted-users`, you can specify groups by
              prefixing them with `@`. Also, you can
              allow all users by specifying `*`. The
              default is `*`. Note that trusted users are
              always allowed to connect.
            '';
          };
        };
      };
      default = { };
      description = ''
        Configuration for Nix, see
        <https://nixos.org/manual/nix/stable/command-ref/conf-file.html> or
        {manpage}`nix.conf(5)` for available options.
        The value declared here will be translated directly to the key-value pairs Nix expects.

        You can use {command}`nix-instantiate --eval --strict '<nixpkgs/nixos>' -A config.nix.settings`
        to view the current value. By default it is empty.

        Nix configurations defined under {option}`nix.*` will be translated and applied to this
        option. In addition, configuration specified in {option}`nix.extraOptions` will be appended
        verbatim to the resulting config file.
      '';
    };

    extraOptions = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = ''
        Lines appended verbatim to {file}`nix.conf` after the generated
        settings.  Useful for `!include` of a file that only exists at
        runtime (for example an agenix secret holding access tokens).
      '';
    };

    checkConfig = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to validate that Nix can parse the generated nix.conf.";
    };

    checkAllErrors = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to treat all nix.conf parsing errors as validation failures.";
    };

    registry = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule (
          let
            referenceAttrs = lib.types.attrsOf (
              lib.types.oneOf [
                lib.types.str
                lib.types.int
                lib.types.bool
                lib.types.path
                lib.types.package
              ]
            );
          in
          { config, name, ... }:
          {
            options = {
              from = lib.mkOption {
                type = referenceAttrs;
                example = {
                  type = "indirect";
                  id = "nixpkgs";
                };
                description = "The flake reference to be rewritten.";
              };

              to = lib.mkOption {
                type = referenceAttrs;
                example = {
                  type = "github";
                  owner = "my-org";
                  repo = "my-nixpkgs";
                };
                description = "The flake reference the input is rewritten to.";
              };

              flake = lib.mkOption {
                type = lib.types.nullOr lib.types.attrs;
                default = null;
                example = lib.literalExpression "nixpkgs";
                description = "Flake input used to derive the target.";
              };

              exact = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "Whether the from reference must match exactly.";
              };
            };

            config = {
              from = lib.mkDefault {
                type = "indirect";
                id = name;
              };
              to = lib.mkIf (config.flake != null) (
                lib.mkDefault (
                  {
                    type = "path";
                    path = config.flake.outPath;
                  }
                  // lib.filterAttrs (
                    n: _: n == "lastModified" || n == "rev" || n == "narHash"
                  ) config.flake
                )
              );
            };
          }
        )
      );
      default = { };
      description = "A system-wide flake registry.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.etc."nix/nix.conf".source = configFile;
    environment.etc."nix/registry.json".text = builtins.toJSON {
      version = 2;
      flakes = lib.mapAttrsToList (n: v: {
        inherit (v) from to exact;
      }) cfg.registry;
    };

    dinit.services.nix-daemon = {
      type = "process";
      command = "${cfg.package}/bin/nix-daemon --daemon";
      "env-file" = "/etc/nix/daemon.env";
      depends-on = [
        "tmpfiles"
        "local-fs"
      ];
      waits-for = [
        "nix-store-perms"
      ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "file";
      logfile = "/var/log/nix-daemon.log";
    };

    dinit.services.nix-store-perms = {
      type = "scripted";
      command = pkgs.writeShellScript "nix-store-perms" ''
        ${pkgs.coreutils}/bin/chown -f 0:30000 /nix/store || true
        ${pkgs.coreutils}/bin/chmod -f 1775 /nix/store || true
        ${pkgs.coreutils}/bin/rm -f /nix/var/nix/daemon-socket/socket || true
      '';
      depends-on = [ "tmpfiles" ];
      restart = false;
      "log-type" = "buffer";
    };

    environment.etc."nix/daemon.env".text = ''
      CURL_CA_BUNDLE=${config.security.pki.caBundle}
      ${
        lib.optionalString (config.networking.proxy.default != null) ''
          http_proxy=${config.networking.proxy.default}
          https_proxy=${config.networking.proxy.default}
          no_proxy=${config.networking.proxy.noProxy}
        ''
      }${
        lib.optionalString (config.networking.proxy.allProxy != null) ''
          all_proxy=${config.networking.proxy.allProxy}
        ''
      }
    '';

    environment.systemPackages = [
      cfg.package
    ];

    dinit.tmpfiles.rules = [
      "d /nix/var/nix/daemon-socket 0755 root root - -"

      "R! /nix/var/nix/gcroots/tmp           -    -    -    - -"
      "R! /nix/var/nix/temproots             -    -    -    - -"

      "d  /nix/var                           0755 root root - -"
      "L+ /nix/var/nix/gcroots/booted-system 0755 root root - /run/booted-system"

      # Prevent the current configuration from being garbage-collected.
      "d /nix/var/nix/gcroots -"
      "L+ /nix/var/nix/gcroots/current-system - - - - /run/current-system"
    ];

    users.users = lib.listToAttrs (
      map (nr: {
        name = "nixbld${toString nr}";
        value = {
          description = "Nix build user ${toString nr}";
          uid = builtins.add config.ids.uids.nixbld nr;
          group = "nixbld";
          extraGroups = [ "nixbld" ];
        };
      }) (lib.range 1 cfg.nrBuildUsers)
    );

    users.groups = {
      nixbld.gid = config.ids.gids.nixbld;
    };

    nix.settings = {
      trusted-public-keys = [ "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" ];
      trusted-users = [ "root" ];
      substituters = lib.mkAfter [ "https://cache.nixos.org/" ];
      system-features = [
        "nixos-test"
        "benchmark"
        "big-parallel"
        "kvm"
      ];
    };
  };
}
