# TB321FU 音频：UCM、WirePlumber 和触摸/背光 udev 规则。
{
  lib,
  pkgs,
  tb321fuSrc,
  ...
}:
let
  ucm = pkgs.runCommand "tb321fu-alsa-ucm" { } ''
    mkdir -p $out
    cp -a ${pkgs.alsa-ucm-conf}/share/alsa/ucm2/. $out/
    chmod -R u+w $out
    cp -a ${tb321fuSrc}/resources/hardware/ucm/. $out/
  '';

  audioUdev = pkgs.writeTextDir "lib/udev/rules.d/90-lenovo-tb321fu-audio.rules" (
    lib.concatStringsSep "\n" [
      (builtins.readFile "${tb321fuSrc}/resources/hardware/udev/90-lenovo-tb321fu-touch.rules")
      (builtins.readFile "${tb321fuSrc}/resources/hardware/udev/70-dma-heap-uaccess.rules")
      ''
        ACTION=="add", SUBSYSTEM=="backlight", KERNEL=="ktz8866-backlight", RUN+="${pkgs.coreutils}/bin/chown root:video /sys/class/backlight/%k/brightness"
        ACTION=="add", SUBSYSTEM=="backlight", KERNEL=="ktz8866-backlight", RUN+="${pkgs.coreutils}/bin/chmod 0664 /sys/class/backlight/%k/brightness"
      ''
    ]
  );
in
{
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  environment.variables.ALSA_CONFIG_UCM2 = "${ucm}";

  environment.etc."wireplumber/wireplumber.conf.d/51-lenovo-tb321fu-alsa.conf".text =
    builtins.readFile "${tb321fuSrc}/resources/hardware/wireplumber/51-lenovo-tb321fu-alsa.conf";

  services.udev.packages = [ audioUdev ];
}
