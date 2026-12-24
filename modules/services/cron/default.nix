{
  config,
  pkgs,
  lib,
  ...
}:
with lib;
let
  cfg = config.services.cron;

  systemCronJobsFile = pkgs.writeText "system-crontab" ''
    SHELL=${pkgs.bash}/bin/bash
    PATH=/run/current-system/sw/bin:/run/current-system/sw/sbin
    ${optionalString (cfg.mailto != null) ''
      MAILTO="${cfg.mailto}"
    ''}
    NIX_CONF_DIR=/etc/nix
    ${lib.concatStrings (map (job: job + "\n") cfg.systemCronJobs)}
  '';

  cronNixosPkg = pkgs.cron.override {
    sendmailPath = "/run/wrappers/bin/sendmail";
  };

  allFiles =
    optional (cfg.systemCronJobs != [ ]) systemCronJobsFile
    ++ cfg.cronFiles;
in
{
  imports = [
    ./providers.scheduler.nix
  ];

  options.services.cron = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to enable the Vixie cron daemon.";
    };

    mailto = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Email address to which job output will be mailed.";
    };

    systemCronJobs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = lib.literalExpression ''
        [ "* * * * *  test   ls -l / > /tmp/cronout 2>&1"
          "* * * * *  eelco  echo Hello World > /home/eelco/cronout"
        ]
      '';
      description = "A list of cron jobs appended to the system-wide crontab.";
    };

    cronFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      description = "Extra crontab files appended to the system crontab.";
    };
  };

  config = lib.mkMerge [
    { services.cron.enable = lib.mkDefault (allFiles != [ ]); }
    (lib.mkIf cfg.enable {
      security.wrappers.crontab = {
        setuid = true;
        owner = "root";
        group = "root";
        source = "${cronNixosPkg}/bin/crontab";
      };

      environment.systemPackages = [ cronNixosPkg ];

      environment.etc.crontab = {
        source =
          pkgs.runCommand "crontabs"
            {
              inherit allFiles;
              preferLocalBuild = true;
            }
            ''
              touch $out
              for i in $allFiles; do
                cat "$i" >> $out
              done
            '';
        mode = "0600";
      };

      dinit.services.crond = {
        type = "process";
        command = pkgs.writeShellScript "cron-start" ''
          set -e
          ${pkgs.coreutils}/bin/mkdir -p /var
          (umask 067; ${pkgs.coreutils}/bin/mkdir -p /var/cron)
          if [ ! -e /var/cron/cron.allow ] && [ ! -e /var/cron/cron.deny ]; then
            ${pkgs.coreutils}/bin/touch /var/cron/cron.deny
          fi
          exec ${cronNixosPkg}/bin/cron -n
        '';
        depends-on = [ "local-fs" ];
        restart = true;
        "restart-delay" = 1;
        "log-type" = "buffer";
      };

      providers.scheduler.backend = lib.mkDefault "cron";
    })
  ];
}
