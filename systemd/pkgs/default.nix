# 本地维护的包，由 nixos/system/core/overlays.nix 注入 nixpkgs。
final: prev: {
  bilibili-mpv = final.callPackage ./bilibili-mpv { };
  bookokrat = final.callPackage ./bookokrat { };
  glide-browser = final.wrapFirefox (final.callPackage ./glide { }) {
    pname = "glide-browser";
  };
  go-musicfox = final.callPackage ./musicfox { };
  helium = final.callPackage ./helium { };
  miku-cursors = final.callPackage ./miku-cursors { };
  mouselook = final.callPackage ./mouselook { };
  unifontexmono = final.callPackage ./unifontexmono { };
  wqy-bitmap-song = final.callPackage ./wqy-bitmap-song { };
  zen-browser = final.callPackage ./zen/package.nix { };
}
