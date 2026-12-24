{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.openssh;

  usersWithKeys = lib.filter (
    user:
    user.openssh.authorizedKeys.keys != [ ]
    || user.openssh.authorizedKeys.keyFiles != [ ]
  ) (lib.attrValues config.users.users);

  authKeysFiles = lib.listToAttrs (
    map (user: lib.nameValuePair "ssh/authorized_keys.d/${user.name}" {
      mode = "0444";
      source = pkgs.writeText "${user.name}-authorized_keys" ''
        ${lib.concatStringsSep "\n" user.openssh.authorizedKeys.keys}
        ${lib.concatMapStrings (file: lib.readFile file + "\n") user.openssh.authorizedKeys.keyFiles}
      '';
    }) usersWithKeys
  );

  usersWithPrincipals = lib.filter (user: user.openssh.authorizedPrincipals != [ ]) (
    lib.attrValues config.users.users
  );

  authPrincipalsFiles = lib.listToAttrs (
    map (user: lib.nameValuePair "ssh/authorized_principals.d/${user.name}" {
      mode = "0444";
      text = lib.concatStringsSep "\n" user.openssh.authorizedPrincipals;
    }) usersWithPrincipals
  );

  settingsFile = settingsFormat.generate "sshd.conf-settings" (
    lib.filterAttrs (name: value: value != null) cfg.settings
  );
  configFile = pkgs.runCommand "sshd.conf-final" { } ''
    cat ${settingsFile} - > $out <<EOL
    ${cfg.extraConfig}
    EOL
  '';
  settingsFormat =
    let
      # reports boolean as yes / no
      mkValueString =
        v:
        if lib.isInt v then
          toString v
        else if lib.isString v then
          v
        else if true == v then
          "yes"
        else if false == v then
          "no"
        else
          throw "unsupported type ${builtins.typeOf v}: ${(lib.generators.toPretty { }) v}";

      base = pkgs.formats.keyValue {
        listsAsDuplicateKeys = true;
        mkKeyValue = k: v: "${k} ${mkValueString v}";
      };
      # OpenSSH is very inconsistent with options that can take multiple values.
      # For some of them, they can simply appear multiple times and are appended, for others the
      # values must be separated by whitespace or even commas.
      # Consult either sshd_config(5) or, as last resort, the OpehSSH source for parsing
      # the options at servconf.c:process_server_config_line_depth() to determine the right "mode"
      # for each. But fortunaly this fact is documented for most of them in the manpage.
      commaSeparated = [
        "Ciphers"
        "KexAlgorithms"
        "Macs"
      ];
      spaceSeparated = [
        "AuthorizedKeysFile"
        "AllowGroups"
        "AllowUsers"
        "DenyGroups"
        "DenyUsers"
      ];
    in
    {
      inherit (base) type;

      generate =
        name: value:
        let
          transformedValue = lib.mapAttrs (
            key: val:
            if lib.isList val then
              if lib.elem key commaSeparated then
                lib.concatStringsSep "," (map toString val)
              else if lib.elem key spaceSeparated then
                lib.concatStringsSep " " (map toString val)
              else
                val
            else
              val
          ) value;
        in
        base.generate name transformedValue;
    };

  session_rundir =
    if (config.services.sessiond or { enable = false; }).enable then
      "session optional ${config.services.sessiond.package}/lib/security/pam_sessiond.so"
    else if config.services.logind.enable then
      "session optional ${pkgs.elogind}/lib/security/pam_elogind.so"
    else if config.services.seatd.enable then
      "session optional ${pkgs.pam_rundir}/lib/security/pam_rundir.so"
    else
      false;
in
{
  options.services.openssh = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether to enable [openssh](${pkgs.openssh.meta.homepage}) as a system service.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.openssh;
      defaultText = lib.literalExpression "pkgs.openssh";
      description = ''
        The package to use for `openssh`.
      '';
    };

    allowSFTP = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable the SFTP subsystem.";
    };

    sftpServerExecutable = lib.mkOption {
      type = lib.types.str;
      description = "The SFTP server executable.";
    };

    sftpFlags = lib.mkOption {
      type = with lib.types; listOf str;
      default = [ ];
      description = "Additional command-line flags to pass to the SFTP server.";
    };

    ports = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      default = [ 22 ];
      description = "Ports the SSH daemon listens on.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to open the configured ports in the firewall.";
    };

    listenAddresses = lib.mkOption {
      type = with lib.types; listOf (submodule {
        options = {
          addr = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Host, IPv4 or IPv6 address to listen on.";
          };
          port = lib.mkOption {
            type = lib.types.nullOr lib.types.port;
            default = null;
            description = "Port to listen on.";
          };
        };
      });
      default = [ ];
      description = "Addresses and ports to listen on.";
    };

    hostKeys = lib.mkOption {
      type = lib.types.listOf lib.types.attrs;
      default = [
        {
          type = "rsa";
          bits = 4096;
          path = "/etc/ssh/ssh_host_rsa_key";
        }
        {
          type = "ed25519";
          path = "/etc/ssh/ssh_host_ed25519_key";
        }
        {
          type = "mldsa44-ed25519";
          path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
        }
      ];
      description = "Host keys to generate and configure for sshd.";
    };

    generateHostKeys = lib.mkOption {
      type = lib.types.bool;
      default = cfg.enable;
      description = "Whether to generate missing SSH host keys.";
    };

    enableRecommendedAlgorithms = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Use the algorithms recommended by NixOS.";
    };

    authorizedKeysFiles = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional files to read for authorized public keys.";
    };

    authorizedKeysInHomedir = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to read ~/.ssh/authorized_keys.";
    };

    authorizedKeysCommand = lib.mkOption {
      type = lib.types.str;
      default = "none";
      description = "Program used to look up authorized keys.";
    };

    authorizedKeysCommandUser = lib.mkOption {
      type = lib.types.str;
      default = "nobody";
      description = "User under which authorizedKeysCommand runs.";
    };

    extraConfig = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Extra configuration appended to sshd_config.";
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = settingsFormat.type;
        options = {
          AddressFamily = lib.mkOption {
            type = lib.types.enum [
              "any"
              "inet"
              "inet6"
            ];
            default = "any";
            description = ''
              Specifies which address family should be used by {manpage}`sshd(8)`.
            '';
          };

          Banner = lib.mkOption {
            type = lib.types.either (lib.types.enum [ "none" ]) lib.types.path;
            default = "none";
            description = ''
              The contents of the specified file are sent to the remote user before authentication is
              allowed. If the argument is `none` then no banner is displayed.
            '';
          };

          HostKey = lib.mkOption {
            type = with lib.types; listOf path;
            default = [ ];
            description = ''
              Specifies a file containing a private host key used by {manpage}`sshd(8)`.
            '';
          };

          LogLevel = lib.mkOption {
            type = lib.types.enum [
              "QUIET"
              "FATAL"
              "ERROR"
              "INFO"
              "VERBOSE"
              "DEBUG"
              "DEBUG1"
              "DEBUG2"
              "DEBUG3"
            ];
            default = "INFO"; # upstream default
            description = ''
              Gives the verbosity level that is used when logging messages from {manpage}`sshd(8)`. Logging with a `DEBUG` level
              violates the privacy of users and is not recommended.
            '';
          };

          UsePAM = lib.mkEnableOption "PAM authentication" // {
            default = true;
          };

          PasswordAuthentication = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = ''
              Specifies whether password authentication is allowed.
            '';
          };

          PermitRootLogin = lib.mkOption {
            default = "prohibit-password";
            type = lib.types.enum [
              "yes"
              "without-password"
              "prohibit-password"
              "forced-commands-only"
              "no"
            ];
            description = ''
              Whether the root user can login using ssh.
            '';
          };

          ListenAddress = lib.mkOption {
            type = with lib.types; coercedTo str lib.singleton (listOf str);
            default = [ ];
            description = ''
              Specifies the local addresses {manpage}`sshd(8)` should listen on.
            '';
          };

          Port = lib.mkOption {
            # type = with lib.types; coercedTo port lib.singleton (listOf port);
            type = with lib.types; listOf port;
            default = [ 22 ];
            description = ''
              Specifies the port number that {manpage}`sshd(8)` listens on.
            '';
          };

          KbdInteractiveAuthentication = lib.mkOption {
            type = lib.types.bool;
            default = cfg.settings.PasswordAuthentication;
            defaultText = lib.literalExpression "config.services.openssh.settings.PasswordAuthentication";
            description = ''
              Specifies whether keyboard-interactive authentication is allowed.
            '';
          };

          KexAlgorithms = lib.mkOption {
            type = lib.types.nullOr (lib.types.listOf lib.types.str);
            default =
              if cfg.enableRecommendedAlgorithms then
                [
                  "mlkem768x25519-sha256"
                  "sntrup761x25519-sha512"
                  "sntrup761x25519-sha512@openssh.com"
                  "curve25519-sha256"
                  "curve25519-sha256@libssh.org"
                  "diffie-hellman-group-exchange-sha256"
                ]
              else
                null;
            description = ''
              Allowed key exchange algorithms

              Uses the lower bound recommended in both
              <https://stribika.github.io/2015/01/04/secure-secure-shell.html>
              and
              <https://infosec.mozilla.org/guidelines/openssh#modern-openssh-67>
            '';
          };
          Macs = lib.mkOption {
            type = lib.types.nullOr (lib.types.listOf lib.types.str);
            default =
              if cfg.enableRecommendedAlgorithms then
                [
                  "hmac-sha2-512-etm@openssh.com"
                  "hmac-sha2-256-etm@openssh.com"
                  "umac-128-etm@openssh.com"
                ]
              else
                null;
            description = ''
              Allowed MACs

              Defaults to recommended settings from both
              <https://stribika.github.io/2015/01/04/secure-secure-shell.html>
              and
              <https://infosec.mozilla.org/guidelines/openssh#modern-openssh-67>
            '';
          };
          StrictModes = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = ''
              Whether sshd should check file modes and ownership of directories
            '';
          };
          Ciphers = lib.mkOption {
            type = lib.types.nullOr (lib.types.listOf lib.types.str);
            default =
              if cfg.enableRecommendedAlgorithms then
                [
                  "chacha20-poly1305@openssh.com"
                  "aes256-gcm@openssh.com"
                  "aes128-gcm@openssh.com"
                  "aes256-ctr"
                  "aes192-ctr"
                  "aes128-ctr"
                ]
              else
                null;
            description = ''
              Allowed ciphers

              Defaults to recommended settings from both
              <https://stribika.github.io/2015/01/04/secure-secure-shell.html>
              and
              <https://infosec.mozilla.org/guidelines/openssh#modern-openssh-67>
            '';
          };
        };
      };
      default = { };
      description = ''
        `openssh` configuration. See {manpage}`sshd_config(5)`
        for additional details.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.openssh.sftpServerExecutable = lib.mkDefault "${cfg.package}/libexec/sftp-server";
    services.openssh.settings = {
      HostKey = map (key: key.path) cfg.hostKeys;

      "Subsystem sftp" =
        lib.mkIf cfg.allowSFTP "${cfg.sftpServerExecutable} ${lib.concatStringsSep " " cfg.sftpFlags}";

      Port = lib.mkDefault cfg.ports;

      ListenAddress = lib.mkDefault (
        lib.concatMap (
          la:
          if la.addr == null then
            [ ]
          else if la.port != null then
            [ "${la.addr}:${toString la.port}" ]
          else
            map (port: "${la.addr}:${toString port}") cfg.ports
        ) cfg.listenAddresses
      );

      AuthorizedKeysFile = lib.mkDefault (
        (lib.optional cfg.authorizedKeysInHomedir "%h/.ssh/authorized_keys")
        ++ [ "/etc/ssh/authorized_keys.d/%u" ]
        ++ cfg.authorizedKeysFiles
      );

      AuthorizedKeysCommand = lib.mkIf (cfg.authorizedKeysCommand != "none") cfg.authorizedKeysCommand;
      AuthorizedKeysCommandUser =
        lib.mkIf (cfg.authorizedKeysCommand != "none") cfg.authorizedKeysCommandUser;

      AuthorizedPrincipalsFile = lib.mkIf (authPrincipalsFiles != { }) "/etc/ssh/authorized_principals.d/%u";
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall cfg.ports;

    dinit.tasks.ssh-keygen = lib.mkIf cfg.generateHostKeys {
      description = "generate ssh host keys";
      log = { };
      command = pkgs.writeShellScript "ssh-keygen.sh" ''
        set -e
        ${lib.concatMapStrings (key: ''
          if ! [ -s ${lib.escapeShellArg key.path} ]; then
            if ! [ -h ${lib.escapeShellArg key.path} ]; then
              ${pkgs.coreutils}/bin/rm -f ${lib.escapeShellArg key.path}
            fi
            key_dir="$(${pkgs.coreutils}/bin/dirname ${lib.escapeShellArg key.path})"
            ${pkgs.coreutils}/bin/mkdir -p "$key_dir"
            ${pkgs.coreutils}/bin/chmod 0755 "$key_dir"
            ${cfg.package}/bin/ssh-keygen \
              -t ${lib.escapeShellArg key.type} \
              ${lib.optionalString (key ? bits) "-b ${toString key.bits}"} \
              ${lib.optionalString (key ? comment) "-C ${lib.escapeShellArg key.comment}"} \
              ${lib.optionalString (key ? openSSHFormat && key.openSSHFormat) "-o"} \
              -f ${lib.escapeShellArg key.path} -N ""
          fi
        '') cfg.hostKeys}
      '';
    };

    # sshd 的 dinit 服务。ssh-keygen 任务生成 /var/lib/sshd 下的主机密钥。
    dinit.services.sshd = {
      type = "process";
      command = "${cfg.package}/bin/sshd -D -e -f /etc/ssh/sshd_config";
      depends-on = [
        "tmpfiles"
        "local-fs"
      ];
      waits-for = lib.optionals cfg.generateHostKeys [ "ssh-keygen" ] ++ [ "syslogd" ];
      restart = true;
      "restart-delay" = 1;
    };

    environment.etc = {
      "ssh/sshd_config".source = configFile;
    } // authKeysFiles // authPrincipalsFiles;

    security.pam.services.sshd = lib.mkIf cfg.settings.UsePAM {
      text = ''
        # Account management.
        account required pam_unix.so debug # unix (order 10900)

        # Authentication management.
        auth sufficient pam_unix.so likeauth try_first_pass debug # unix (order 11500)
        auth required pam_deny.so debug # deny (order 12300)

        # Password management.
        password sufficient pam_unix.so nullok yescrypt debug # unix (order 10200)

        # Session management.
        session required pam_env.so debug conffile=/etc/security/pam_env.conf readenv=0 # env (order 10100)
        session required pam_unix.so debug # unix (order 10200)

        ${lib.optionalString (session_rundir != false) session_rundir}

        session required pam_loginuid.so debug # loginuid (order 10300)
        session required pam_limits.so
      '';
    };

    # TODO: move this into programs.ssh maybe?
    environment.systemPackages = [
      cfg.package
    ];

    dinit.tmpfiles.rules = [
      "d /var/lib/sshd 0755 root root -"
      # sshd 的 privilege separation 目录
      "d /run/sshd 0755 root root -"
    ];

    users.users.sshd = {
      group = "sshd";
      description = "SSH privilege separation user";
    };

    users.groups = {
      sshd = { };
    };
  };
}
