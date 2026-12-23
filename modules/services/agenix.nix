# age 解密共享选项与 dinit 启动服务。
{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.services.agenix = {
    enable = lib.mkEnableOption "age-encrypted secrets";

    identityFile = lib.mkOption {
      type = lib.types.str;
      default = "/persistent/etc/ssh/ssh_host_ed25519_key";
      description = "age identity (usually the sshd host key).";
    };

    secrets = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            source = lib.mkOption {
              type = lib.types.path;
              description = "Encrypted .age file.";
            };
            owner = lib.mkOption {
              type = lib.types.str;
              default = "root:root";
              description = "user:group to own the decrypted file.";
            };
            mode = lib.mkOption {
              type = lib.types.str;
              default = "0400";
              description = "File mode of the decrypted file.";
            };
          };
        }
      );
      default = { };
      description = "Secrets to decrypt to /run/agenix/<name>.";
    };
  };

  config =
    let
      cfg = config.services.agenix;
      decrypt = pkgs.writeShellScript "agenix-decrypt" ''
        set -eu
        key=${lib.escapeShellArg cfg.identityFile}
        [ -r "$key" ] || exit 0
        mkdir -p /run/agenix
        ${lib.concatStrings (
          lib.mapAttrsToList (name: secret: ''
            ${pkgs.age}/bin/age -d -i "$key" ${secret.source} > /run/agenix/${name} \
              2> >(${pkgs.gnugrep}/bin/grep -v "pq-warning" >&2)
            ${pkgs.coreutils}/bin/chown ${secret.owner} /run/agenix/${name}
            ${pkgs.coreutils}/bin/chmod ${secret.mode} /run/agenix/${name}
          '') cfg.secrets
        )}
      '';
    in
    lib.mkIf cfg.enable {
      dinit.services.agenix = {
        type = "scripted";
        command = decrypt;
        depends-on = [
          "tmpfiles"
          "local-fs"
        ];
        restart = false;
        "log-type" = "buffer";
      };
    };
}
