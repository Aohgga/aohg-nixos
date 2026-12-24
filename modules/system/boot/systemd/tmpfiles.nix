# 官方 systemd.tmpfiles 选项的 dinit 版：规则交给 dinit.tmpfiles。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.systemd.tmpfiles;

  attrsWith' =
    placeholder: elemType:
    lib.types.attrsWith {
      inherit elemType placeholder;
    };

  escapeArgument = lib.strings.escapeC [
    "\t"
    "\n"
    "\r"
    " "
    "\\"
  ];

  settingsOption = {
    description = ''
      Declare tmpfiles.d rules using structured attributes.
    '';
    default = { };
    type = attrsWith' "config-name" (
      attrsWith' "path" (
        attrsWith' "tmpfiles-type" (
          lib.types.submodule (
            { name, config, ... }:
            {
              options.type = lib.mkOption {
                type = lib.types.str;
                default = name;
                defaultText = "‹tmpfiles-type›";
                description = "The tmpfiles.d type.";
              };
              options.mode = lib.mkOption {
                type = lib.types.str;
                default = "-";
                description = "File access mode.";
              };
              options.user = lib.mkOption {
                type = lib.types.str;
                default = "-";
                description = "Owner user.";
              };
              options.group = lib.mkOption {
                type = lib.types.str;
                default = "-";
                description = "Owner group.";
              };
              options.age = lib.mkOption {
                type = lib.types.str;
                default = "-";
                description = "Cleanup age.";
              };
              options.argument = lib.mkOption {
                type = lib.types.str;
                default = "";
                description = "Type-specific argument.";
              };
            }
          )
        )
      )
    );
  };

  settingsEntryToRule = path: entry: ''
    '${entry.type}' '${path}' '${entry.mode}' '${entry.user}' '${entry.group}' '${entry.age}' ${escapeArgument entry.argument}
  '';

  pathsToRules = lib.mapAttrsToList (
    path: types:
    lib.concatStrings (lib.mapAttrsToList (_type: settingsEntryToRule path) types)
  );

  settingRules = lib.concatLists (
    lib.mapAttrsToList (_name: paths: pathsToRules paths) cfg.settings
  );

  packagesRules =
    pkgs.runCommand "systemd-tmpfiles-packages.conf" { } ''
      touch $out
      shopt -s nullglob
      ${lib.concatMapStrings (
        pkg: ''
          files=(${pkg}/lib/tmpfiles.d/*.conf)
          if [ "''${#files[@]}" -eq 0 ]; then
            echo "ERROR: ${pkg} contains no lib/tmpfiles.d/*.conf" >&2
            exit 1
          fi
          for f in "''${files[@]}"; do
            cat "$f" >> $out
          done
        ''
      ) cfg.packages}
    '';
in
{
  options.systemd.tmpfiles = {
    rules = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "d /tmp 1777 root root 10d" ];
      description = "tmpfiles.d rule lines.";
    };

    settings = lib.mkOption settingsOption;

    packages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      apply = map lib.getLib;
      description = "Packages containing lib/tmpfiles.d/*.conf rules.";
    };
  };

  config = lib.mkIf (cfg.rules != [ ] || cfg.settings != { } || cfg.packages != [ ]) {
    dinit.tmpfiles.rules = cfg.rules ++ settingRules;

    environment.etc."tmpfiles.d/zz-systemd-tmpfiles-packages.conf" =
      lib.mkIf (cfg.packages != [ ]) {
        source = packagesRules;
      };
  };
}
