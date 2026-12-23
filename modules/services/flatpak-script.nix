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
    run_remote_add ${flatpak}/bin/flatpak remote-add --system --if-not-exists \
      ${
        lib.escapeShellArgs (
          [
            remote.name
            remote.location
          ]
          ++ lib.optional (remote.gpg-import != null) "--gpg-import=${remote.gpg-import}"
          ++ lib.optional (remote.args != null) remote.args
        )
      }
  '') cfg.remotes;
  overrideCommands = lib.mapAttrsToList overrideArgs overrides;
in
pkgs.writeShellScript "flatpak-remotes" ''
  set -u

  # 开机时网络可能尚未就绪；暂存错误重试，避免把 DNS 瞬间失败写进启动日志。
  run_remote_add() {
    for attempt in $(${pkgs.coreutils}/bin/seq 1 30); do
      if "$@" >/dev/null 2>&1; then
        return 0
      fi
      ${pkgs.coreutils}/bin/sleep 2
    done
    "$@" || true
  }

  ${lib.concatStringsSep "\n" (remoteCommands ++ overrideCommands)}
''
