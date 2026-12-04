{ pkgs, ... }:
{
  programs.gpu-screen-recorder = {
    enable = true;
    package = pkgs.gpu-screen-recorder.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./gpu-screen-recorder/cursor-bgra.patch ];
    });
  };

  environment.systemPackages = [ pkgs.slurp ];
}
