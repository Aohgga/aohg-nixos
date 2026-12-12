# agenix 风格的 secret 解密服务。
#
# 在启动时用 age 身份把密文解密到 /run/agenix/。与 NixOS 模块一样，
# 只提供 options，host 声明 secrets 与身份文件。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.agenix;
in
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

  config = lib.mkIf cfg.enable {
    dinit.services.agenix = {
      type = "scripted";
      command = pkgs.writeShellScript "agenix-decrypt" ''
        set -eu
        key=${lib.escapeShellArg cfg.identityFile}
        [ -r "$key" ] || exit 0
        mkdir -p /run/agenix
        ${lib.concatStrings (
          lib.mapAttrsToList (
            name: secret: ''
              # age 1.3+ 会对非 PQ 混合格式的密文打 pq-warning；这不是
              # 错误（解密照常成功），过滤掉以免开机日志刷屏。
              ${pkgs.age}/bin/age -d -i "$key" ${secret.source} > /run/agenix/${name} \
                2> >(${pkgs.gnugrep}/bin/grep -v "pq-warning" >&2)
              ${pkgs.coreutils}/bin/chown ${secret.owner} /run/agenix/${name}
              ${pkgs.coreutils}/bin/chmod ${secret.mode} /run/agenix/${name}
            ''
          ) cfg.secrets
        )}
      '';
      depends-on = [
        "tmpfiles"
        "local-fs"
      ];
      restart = false;
      "log-type" = "buffer";
    };
  };
}
