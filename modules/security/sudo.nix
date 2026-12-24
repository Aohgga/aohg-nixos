{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.security.sudo;

  toUserString = user: if lib.isInt user then "#${toString user}" else "${user}";
  toGroupString = group: if lib.isInt group then "%#${toString group}" else "%${group}";

  toCommandOptionsString =
    options: "${lib.concatStringsSep ":" options}${lib.optionalString (lib.length options != 0) ":"} ";

  toCommandsString =
    commands:
    lib.concatStringsSep ", " (
      map (
        command:
        if lib.isString command then
          command
        else
          "${toCommandOptionsString command.options}${command.command}"
      ) commands
    );
in
{
  imports = [ ./sudo-privileges.nix ];

  options.security.sudo = {
    defaultOptions = lib.mkOption {
      type = with lib.types; listOf str;
      default = [ "SETENV" ];
      description = ''
        Options used for the default rules, granting `root` and the `wheel`
        group permission to run any command as any user.
      '';
    };

    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable sudo.";
    };

    package = lib.mkPackageOption pkgs "sudo" { };

    wheelNeedsPassword = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether users in the wheel group must provide a password.";
    };

    execWheelOnly = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Only allow members of the wheel group to execute sudo.";
    };

    configFile = lib.mkOption {
      type = lib.types.lines;
      description = "Contents of the /etc/sudoers file.";
    };

    extraRules = lib.mkOption {
      default = [ ];
      description = "Extra sudoers rules.";
      type = with lib.types; listOf (submodule {
        options = {
          users = lib.mkOption {
            type = with lib.types; listOf (either str int);
            default = [ ];
            description = "Users or UIDs this rule applies to.";
          };

          groups = lib.mkOption {
            type = with lib.types; listOf (either str int);
            default = [ ];
            description = "Groups or GIDs this rule applies to.";
          };

          host = lib.mkOption {
            type = lib.types.str;
            default = "ALL";
            description = "Host this rule applies to.";
          };

          runAs = lib.mkOption {
            type = lib.types.str;
            default = "ALL:ALL";
            description = "User/group the command is allowed to run as.";
          };

          commands = lib.mkOption {
            type = with lib.types; listOf (
              either str (submodule {
                options = {
                  command = lib.mkOption {
                    type = lib.types.str;
                    description = "Command to allow.";
                  };

                  options = lib.mkOption {
                    type = with lib.types; listOf (enum [
                      "NOPASSWD"
                      "PASSWD"
                      "NOEXEC"
                      "EXEC"
                      "SETENV"
                      "NOSETENV"
                      "LOG_INPUT"
                      "NOLOG_INPUT"
                      "LOG_OUTPUT"
                      "NOLOG_OUTPUT"
                      "MAIL"
                      "NOMAIL"
                      "FOLLOW"
                      "NOFLLOW"
                      "INTERCEPT"
                      "NOINTERCEPT"
                    ]);
                    default = [ ];
                    description = "Options for the command.";
                  };
                };
              })
            );
            description = "Commands this rule allows.";
          };
        };
      });
    };

    extraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Extra configuration appended to sudoers.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.package.pname != "sudo-rs";
        message = "NixOS' sudo module does not support sudo-rs; see security.sudo-rs instead.";
      }
    ];

    security.sudo.extraRules =
      let
        defaultRule =
          { users ? [ ], groups ? [ ], opts ? [ ] }:
          [
            {
              inherit users groups;
              commands = [
                {
                  command = "ALL";
                  options = opts ++ cfg.defaultOptions;
                }
              ];
            }
          ];
      in
      lib.mkMerge [
        (lib.mkOrder 400 (defaultRule { users = [ "root" ]; }))
        (lib.mkOrder 600 (defaultRule {
          groups = [ "wheel" ];
          opts = lib.optional (!cfg.wheelNeedsPassword) "NOPASSWD";
        }))
      ];

    security.sudo.configFile = lib.concatStringsSep "\n" (
      lib.filter (s: s != "") [
        ''
          # Don't edit this file. Set the NixOS options ‘security.sudo.configFile’
          # or ‘security.sudo.extraRules’ instead.
        ''
        (lib.pipe cfg.extraRules [
          (lib.filter (rule: lib.length rule.commands != 0))
          (map (rule: [
            (map (
              user:
              "${toUserString user}     ${rule.host}=(${rule.runAs})    ${toCommandsString rule.commands}"
            ) rule.users)
            (map (
              group:
              "${toGroupString group}  ${rule.host}=(${rule.runAs})    ${toCommandsString rule.commands}"
            ) rule.groups)
          ]))
          lib.flatten
          (lib.concatStringsSep "\n")
        ])
        "\n"
        (lib.optionalString (cfg.extraConfig != "") ''
          # extraConfig
          ${cfg.extraConfig}
        '')
      ]
    );

    security.wrappers =
      let
        owner = "root";
        group = if cfg.execWheelOnly then "wheel" else "root";
        setuid = true;
        permissions = if cfg.execWheelOnly then "u+rx,g+x" else "u+rx,g+x,o+x";
      in
      {
        sudo = {
          source = "${cfg.package.out}/bin/sudo";
          inherit
            owner
            group
            setuid
            permissions
            ;
        };
        sudoedit = {
          source = "${cfg.package.out}/bin/sudoedit";
          inherit
            owner
            group
            setuid
            permissions
            ;
        };
      };

    environment.systemPackages = [ cfg.package ];

    security.pam.services.sudo.text = ''
      # Account management.
      account required pam_unix.so # unix (order 10900)

      # Authentication management.
      auth sufficient pam_unix.so likeauth try_first_pass # unix (order 11500)
      auth required pam_deny.so # deny (order 12300)

      # Password management.
      password sufficient pam_unix.so nullok yescrypt # unix (order 10200)

      # Session management.
      session required pam_env.so conffile=/etc/security/pam_env.conf readenv=0 # env (order 10100)
      session required pam_unix.so # unix (order 10200)
      session required pam_limits.so
    '';

    environment.etc.sudoers = {
      source =
        pkgs.runCommand "sudoers"
          {
            src = pkgs.writeText "sudoers-in" cfg.configFile;
            preferLocalBuild = true;
          }
          "${pkgs.buildPackages.sudo}/sbin/visudo -f $src -c && cp $src $out";
      mode = "0440";
    };

    providers.privileges.backend = lib.mkDefault "sudo";
  };
}
