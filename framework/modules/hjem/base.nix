# Vendored from hjem's modules/finix/base.nix (feel-co/hjem @ ac916fbd),
# with the activation tasks rewritten for dinit:
#   - finit.tasks -> dinit.tasks
#   - finit `conditions` -> dinit `depends-on`
# Keep in sync with the pin in lon.lock when updating hjem.
{ hjemSrc }:
{
  config,
  hjem-lib,
  lib,
  options,
  pkgs,
  utils,
  ...
}: let
  inherit
    (builtins)
    attrNames
    attrValues
    concatLists
    concatMap
    concatStringsSep
    filter
    listToAttrs
    toJSON
    typeOf
    ;
  inherit (hjem-lib) fileToJson;
  inherit (lib.attrsets) filterAttrs nameValuePair optionalAttrs;
  inherit (lib.meta) getExe;
  inherit
    (lib.modules)
    importApply
    mkDefault
    mkMerge
    ;
  inherit (lib.strings) concatMapStringsSep;
  inherit (lib.trivial) flip pipe;
  inherit (lib.types) submoduleWith;

  osConfig = config;

  cfg = config.hjem;
  _class = "nixos";

  enabledUsers = filterAttrs (_: u: u.enable) cfg.users;
  disabledUsers = filterAttrs (_: u: !u.enable) cfg.users;

  userFiles = user: [
    user.files
    user.xdg.cache.files
    user.xdg.config.files
    user.xdg.data.files
    user.xdg.state.files
  ];

  hjemCli = getExe cfg.cli.package;
  hjemPkg = cfg.cli.package;
  actualLinker =
    if cfg.linker == null
    then hjemPkg
    else cfg.linker;
  useExternalLinker = actualLinker != hjemPkg;
  linkerExe = getExe actualLinker;
  prefix =
    if (typeOf cfg.linkerOptions == "set") && cfg.linkerOptions ? prefix
    then cfg.linkerOptions.prefix
    else ".backup-";
  linkerArgFlags =
    if !useExternalLinker
    then ""
    else if typeOf cfg.linkerOptions == "set"
    then let
      optsFile = pkgs.writeText "hjem-linker-options.json" (toJSON cfg.linkerOptions);
    in ''--linker-arg --linker-opts --linker-arg ${optsFile}''
    else concatMapStringsSep " " (arg: ''--linker-arg "${arg}"'') cfg.linkerOptions;
  externalLinkerFlags =
    if useExternalLinker
    then ''--external-linker "${linkerExe}" ${linkerArgFlags}''
    else "";

  newManifests = let
    writeManifest = user: let
      name = "manifest-${user.user}.json";
    in
      pkgs.writeTextFile {
        inherit name;
        destination = "/${name}";
        text = toJSON {
          version = 3;
          files = concatMap (flip pipe [
            attrValues
            (filter (x: x.enable))
            (map fileToJson)
          ]) (userFiles user);
        };
        checkPhase = ''
          set -e
          CUE_CACHE_DIR=$(pwd)/.cache
          CUE_CONFIG_DIR=$(pwd)/.config

          ${getExe pkgs.cue} vet -c ${hjemSrc + "/manifest/v3.cue"} $target
        '';
      };
  in
    pkgs.symlinkJoin {
      name = "hjem-manifests";
      paths = map writeManifest (attrValues enabledUsers);
    };

  hjemSubmodule = submoduleWith {
    description = "Hjem submodule for Finix";
    class = "hjem";
    specialArgs =
      cfg.specialArgs
      // {
        inherit
          hjem-lib
          osConfig
          pkgs
          utils
          ;
        osOptions = options;
      };
    modules = concatLists [
      [
        (hjemSrc + "/modules/common/user.nix")
        (
          {
            config,
            name,
            ...
          }: let
            user = osConfig.users.users.${name};
          in {
            assertions = [
              {
                assertion = config.enable -> user.enable;
                message = "Enabled Hjem user '${name}' must also be configured and enabled in NixOS.";
              }
            ];

            user = mkDefault user.name;
            directory = mkDefault user.home;
            clobberFiles = mkDefault cfg.clobberByDefault;
          }
        )
      ]
      # Evaluate additional modules under 'hjem.users.<username>' so that
      # module systems built on Hjem are more ergonomic.
      cfg.extraModules
    ];
  };
in {
  inherit _class;

  imports = [
    (importApply (hjemSrc + "/modules/common/top-level.nix") {inherit hjemSubmodule _class;})
  ];

  config = mkMerge [
    (optionalAttrs (options ? system.extraDependencies) {
      system.extraDependencies = concatMap (u: u.extraDependencies) (attrValues enabledUsers);
    })

    {
      # hjem is two steps: a root preparation service (manifest dir, host
      # hooks, cleanup) and one activate service per user that runs as that
      # user, so the home stays user-owned.  A single merged service would have
      # to drop privileges (runuser) and that proved unreliable under dinit;
      # `run-as` is the mechanism dinit itself supervises correctly.
      dinit.tasks = {
        hjem = {
          description = "Prepare /var/lib/hjem and run host home hooks";
          depends-on = [ "tmpfiles" "local-fs" ];
          command = pkgs.writeShellScript "hjem-prepare" (
            let
              oldManifests = "/var/lib/hjem";
              cleanup = lib.concatMapStrings (user: ''
                ${pkgs.coreutils}/bin/rm -f "${oldManifests}/manifest-${user.user}.json"
              '') (attrValues disabledUsers);
            in ''
              ${pkgs.coreutils}/bin/mkdir -p ${oldManifests}
              ${lib.concatMapStrings (user: ''
                ${pkgs.coreutils}/bin/chown ${user.user} ${oldManifests} 2>/dev/null || true
              '') (attrValues enabledUsers)}
              ${config.dinit.hjemCommands}
              ${cleanup}
              exit 0
            ''
          );
          restart = false;
          "log-type" = "buffer";
        };
      }
      // optionalAttrs (enabledUsers != {}) (
        listToAttrs (
          concatMap (
            user: let
              username = user.user;
              name = "hjem-activate-${username}";
              manifest = "${newManifests}/manifest-${username}.json";
              state = "/var/lib/hjem/manifest-${username}.json";
            in [
              (nameValuePair name {
                description = "Link files for ${username} from their manifest";
                user = username;
                depends-on = [ "hjem" ];
                command = pkgs.writeShellScript name ''
                  ${hjemCli} internal activate \
                    --manifest "${manifest}" \
                    --state "${state}" \
                    --prefix "${prefix}" \
                    ${externalLinkerFlags} \
                    --json
                '';
                restart = false;
                "log-type" = "buffer";
              })
            ]
          ) (attrValues enabledUsers)
        )
      );
    }
  ];
}