{ config, lib, ... }:
{
  options.providers.privileges = {
    backend = lib.mkOption {
      type = lib.types.enum [ "sudo" ];
    };
  };

  config = lib.mkIf (config.providers.privileges.backend == "sudo") {
    providers.privileges.supportedFeatures = { };
    providers.privileges.command = "/run/wrappers/bin/sudo";

    security.sudo.extraRules = map (rule: {
      users = rule.users;
      groups = rule.groups;
      runAs = if rule.runAs == "*" then "ALL:ALL" else rule.runAs;
      commands = [
        {
          command =
            rule.command
            + (
              if rule.args == [ ] then
                '' ""''
              else
                " " + lib.concatStringsSep " " rule.args
            );
          options = lib.optional (!rule.requirePassword) "NOPASSWD";
        }
      ];
    }) config.providers.privileges.rules;
  };
}
