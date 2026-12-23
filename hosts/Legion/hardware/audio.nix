# Legion 的 PipeWire 配置（共享）。
{ ... }:
{
  aohg.hardware.audio = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    settings."module.x11.bell" = false;
  };
}
