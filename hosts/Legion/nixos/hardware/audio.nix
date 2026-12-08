# 主机层：音频硬件（pipewire）。
{ pkgs, ... }:
{
  programs.pipewire = {
    enable = true;
    alsa.enable = true;
    # libpipewire-module-x11-bell 只在 X11 下有意义；
    # pipewire.conf 的条件是 `module.x11.bell = !false`。
    settings = {
      "module.x11.bell" = false;
    };
  };

  services.rtkit.enable = true;

  environment.systemPackages = [ pkgs.wireplumber ];
}
