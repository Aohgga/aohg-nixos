# 本地维护的包，由 nixos/system/core/packages.nix 的 aohgPkgs overlay 注入。
final: prev: {
  bilibili-mpv = final.callPackage ./bilibili-mpv { };
  bookokrat = final.callPackage ./bookokrat { };
  elyterminal = final.callPackage ./elyterminal { };
  elyoffice = final.callPackage ./elyoffice { };
  glide-browser = final.wrapFirefox (final.callPackage ./glide { }) {
    pname = "glide-browser";
  };
  gpu-screen-recorder = final.callPackage ./gpu-screen-recorder {
    gpu-screen-recorder = prev.gpu-screen-recorder;
  };
  go-musicfox = final.callPackage ./musicfox { };
  helium = final.callPackage ./helium { };
  miku-cursors = final.callPackage ./miku-cursors { };
  mouselook = final.callPackage ./mouselook { };
  unifontexmono = final.callPackage ./unifontexmono { };
  wqy-bitmap-song = final.callPackage ./wqy-bitmap-song { };
  zen-browser = final.callPackage ./zen/package.nix { };
}
