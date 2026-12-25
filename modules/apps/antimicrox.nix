# AntiMicroX：手柄映射工具及电源菜单开关。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antimicrox;
  toggle = pkgs.writeShellScriptBin "antimicrox-toggle" ''
    set -u
    anti=/run/current-system/sw/bin/antimicrox
    pattern='(^|/)\.?antimicrox(-wrapped)?( |$)'
    if ${pkgs.procps}/bin/pgrep -f "$pattern" >/dev/null 2>&1; then
      ${pkgs.procps}/bin/pkill -f "$pattern" >/dev/null 2>&1 || true
      ${pkgs.libnotify}/bin/notify-send -a AntiMicroX -i input-gaming "AntiMicroX 已关闭" >/dev/null 2>&1 || true
    else
      if [ ! -x "$anti" ]; then
        ${pkgs.libnotify}/bin/notify-send -a AntiMicroX -i input-gaming "AntiMicroX 未安装" >/dev/null 2>&1 || true
        exit 1
      fi
      ${pkgs.util-linux}/bin/setsid "$anti" --tray --eventgen uinput >/dev/null 2>&1 < /dev/null &
      ${pkgs.libnotify}/bin/notify-send -a AntiMicroX -i input-gaming "AntiMicroX 已开启" >/dev/null 2>&1 || true
    fi
  '';
in
{
  options.programs.antimicrox.enable = lib.mkEnableOption "AntiMicroX 手柄映射和开关命令";

  config = lib.mkIf cfg.enable {
    hardware.uinput.enable = true;
    hardware.uinput.group = lib.mkDefault "input";
    aohg.persistence.home.directories = [ ".config/antimicrox" ];

    environment.systemPackages = [
      pkgs.antimicrox
      toggle
      # 兼容现有平板菜单中的旧命令名。
      (pkgs.writeShellScriptBin "tb321fu-antimicrox-toggle" ''
        exec antimicrox-toggle "$@"
      '')
    ];
  };
}
