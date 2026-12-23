{
  config,
  lib,
  pkgs,
}:
let
  cfg = config.services.flatpak;
  flatpak = cfg.package;
  overrides = if cfg.overrides ? settings then cfg.overrides.settings else cfg.overrides;
  # 支持我们实际使用的 Context.filesystems / Context.sockets / Environment。
  overrideArgs =
    app: settings:
    let
      context = settings.Context or { };
      env = settings.Environment or { };
      filesystems = map (x: "--filesystem=${x}") (context.filesystems or [ ]);
      sockets = map (x: "--socket=${x}") (context.sockets or [ ]);
      envs = map (k: "--env=${k}=${toString env.${k}}") (builtins.attrNames env);
      appArg = lib.optionalString (app != "global") " ${app}";
    in
    "${flatpak}/bin/flatpak override --system ${
      lib.escapeShellArgs (filesystems ++ sockets ++ envs)
    }${appArg} || true";
  remoteCommands = map (remote: ''
    ${flatpak}/bin/flatpak remote-add --system --if-not-exists \
      ${
        lib.escapeShellArgs (
          [
            remote.name
            remote.location
          ]
          ++ lib.optional (remote.gpg-import != null) "--gpg-import=${remote.gpg-import}"
          ++ lib.optional (remote.args != null) remote.args
        )
      } || true
  '') cfg.remotes;
  overrideCommands = lib.mapAttrsToList overrideArgs overrides;
in
pkgs.writeShellScript "flatpak-remotes" ''
  set -u
  ${lib.concatStringsSep "\n" (remoteCommands ++ overrideCommands)}
''
