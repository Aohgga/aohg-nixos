# Mech 的 PipeWire 配置（共享）。
{ ... }:
{
  aohg.hardware.audio = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
    settings."module.x11.bell" = false;
  };
}
