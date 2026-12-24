# Mech 的 PipeWire 配置（共享）。
{ ... }:
{
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
    extraConfig.pipewire."99-nixos" = {
      "module.x11.bell" = false;
    };
  };
}
