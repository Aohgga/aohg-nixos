{ den, ... }:
{
  den.aspects.LegionSwayimg = {
    nixos = { ... }: {
      nixpkgs.overlays = [
        (final: prev: {
          swayimg = prev.swayimg.overrideAttrs (old: {
            patches = (old.patches or [ ]) ++ [ ./swayimg/mono-bitmap.patch ];
          });
        })
      ];
    };
  };
}
