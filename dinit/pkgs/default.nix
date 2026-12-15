# 本地维护的包，由 profiles/system.nix 应用到 nixpkgs。
final: prev: {
  bilibili-mpv = final.callPackage ./bilibili-mpv { };
  bookokrat = final.callPackage ./bookokrat { };
  dsh-tui = final.callPackage ./dsh-tui { pkgs = final; };
  elyterminal = final.callPackage ./elyterminal { };
  elyoffice = final.callPackage ./elyoffice { };
  glide-browser = final.wrapFirefox (final.callPackage ./glide { }) {
    pname = "glide-browser";
  };
  go-musicfox = final.callPackage ./musicfox { };
  helium = final.callPackage ./helium { };
  kitty-wrapper = final.callPackage ./kitty-wrapper { pkgs = final; };
  miku-cursors = final.callPackage ./miku-cursors { };
  mouselook = final.callPackage ./mouselook { };
  opencode-i18n-v2 = final.callPackage ./opencode-i18n-v2 { };
  unifontexmono = final.callPackage ./unifontexmono { };
  wqy-bitmap-song = final.callPackage ./wqy-bitmap-song { };
  zen-browser = final.callPackage ./zen { };
}
