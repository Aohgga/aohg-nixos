# 官方 services.displayManager 选项的 dinit 版：会话包汇总不依赖 systemd，
# 显示管理器本身由各自的 dinit 模块实现。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.displayManager;

  installedSessions =
    pkgs.runCommand "desktops"
      {
        preferLocalBuild = true;
        allowSubstitutes = false;
      }
      ''
        mkdir -p "$out/share/"{xsessions,wayland-sessions}

        ${lib.concatMapStrings (pkg: ''
          for n in ${lib.concatStringsSep " " pkg.providedSessions}; do
            if ! test -f ${pkg}/share/wayland-sessions/$n.desktop -o \
                      -f ${pkg}/share/xsessions/$n.desktop; then
              echo "Couldn't find provided session name, $n.desktop, in session package ${pkg.name}:"
              echo "  ${pkg}"
              return 1
            fi
          done

          if test -d ${pkg}/share/xsessions; then
            ${pkgs.buildPackages.lndir}/bin/lndir ${pkg}/share/xsessions $out/share/xsessions
          fi
          if test -d ${pkg}/share/wayland-sessions; then
            ${pkgs.buildPackages.lndir}/bin/lndir ${pkg}/share/wayland-sessions $out/share/wayland-sessions
          fi
        '') cfg.sessionPackages}
      '';
in
{
  options.services.displayManager = {
    enable = lib.mkEnableOption "shared display manager integration";

    defaultSession = lib.mkOption {
      type = lib.types.nullOr (lib.types.str // { description = "session name"; });
      default = null;
      example = "umbriel";
      description = "Graphical session to pre-select where a display manager supports it.";
    };

    sessionData = lib.mkOption {
      internal = true;
      default = { };
      description = "Data exported for display managers' convenience.";
    };

    sessionPackages = lib.mkOption {
      type = lib.types.listOf (
        lib.types.addCheck lib.types.package (
          p: p ? providedSessions && p.providedSessions != [ ] && lib.all lib.isString p.providedSessions
        )
        // {
          description = "package with provided sessions";
          descriptionClass = "composite";
        }
      );
      default = [ ];
      description = ''
        A list of packages containing x11 or wayland session files to be passed to the display manager.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.defaultSession == null || lib.elem cfg.defaultSession cfg.sessionData.sessionNames;
        message = ''
          Default graphical session, ${lib.generators.toPretty { } cfg.defaultSession}, not found.
          Valid names for services.displayManager.defaultSession are:
              ${lib.concatMapStringsSep "\n    " (n: lib.generators.toPretty { } n) cfg.sessionData.sessionNames}
        '';
      }
    ];

    # xsessions/wayland-sessions 需要进入 XDG_DATA_DIRS，某些程序依赖它们存在。
    # 这里并入 PAM 环境；不要写 environment.sessionVariables.XDG_DATA_DIRS，
    # 否则会覆盖 PAM 默认值，只剩这个目录，桌面会话就看不到系统与 Flatpak
    # 的应用目录。
    security.pam.environment.XDG_DATA_DIRS.default = lib.mkIf (cfg.sessionPackages != [ ]) [
      "${cfg.sessionData.desktops}/share"
    ];

    services.displayManager.sessionData = {
      desktops = installedSessions;
      sessionNames = lib.concatMap (p: p.providedSessions) cfg.sessionPackages;
      autologinSession =
        if cfg.defaultSession != null then
          cfg.defaultSession
        else if cfg.sessionData.sessionNames != [ ] then
          lib.head cfg.sessionData.sessionNames
        else
          null;
    };
  };
}
