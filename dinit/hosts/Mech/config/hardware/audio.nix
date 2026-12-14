# 主机层：音频硬件（pipewire）。
{ pkgs, ... }:
{
  programs.pipewire = {
    alsa.enable = true;
    # libpipewire-module-x11-bell 只在 X11 下有意义；
    # pipewire.conf 的条件是 `module.x11.bell = !false`。
    settings = {
      "module.x11.bell" = false;
    };
  };

  environment.systemPackages = [ pkgs.wireplumber ];
}
