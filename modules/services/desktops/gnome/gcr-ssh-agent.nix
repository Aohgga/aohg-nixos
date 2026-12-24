# GCR SSH agent 的官方模块选项，dinit 用户服务实现。
{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.services.gnome.gcr-ssh-agent;
  sshAgentStart = pkgs.writeShellScript "gcr-ssh-agent-start" ''
    export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}"
    ${pkgs.coreutils}/bin/mkdir -p -m 0700 "$XDG_RUNTIME_DIR/gcr"
    exec ${cfg.package}/libexec/gcr-ssh-agent -d "$XDG_RUNTIME_DIR/gcr"
  '';
in
{
  options.services.gnome.gcr-ssh-agent = {
    enable = lib.mkOption {
      default = config.services.gnome.gnome-keyring.enable;
      defaultText = lib.literalExpression "config.services.gnome.gnome-keyring.enable";
      example = true;
      description = "Whether to enable GCR SSH agent.";
      type = lib.types.bool;
    };

    package = lib.mkPackageOption pkgs "GCR" {
      default = [ "gcr_4" ];
    };
  };

  config = lib.mkIf cfg.enable {
    environment.sessionVariables.SSH_AUTH_SOCK =
      "/run/user/${toString config.users.users.aohg.uid}/gcr/ssh";

    dinit.userServices.ssh-agent = {
      type = "process";
      command = sshAgentStart;
      depends-on = [ "dbus-setenv" ];
      restart = true;
      "restart-delay" = 1;
      "log-type" = "buffer";
    };
  };
}
