{ config, pkgs, ... }:
let
  user = config.aohg.primaryUser.name;
  home = config.users.users.${user}.home;
in
{
  aohg.packages = [ pkgs.bookokrat ];

  aohg.persistence.home.directories = [
    ".config/bookokrat"
    ".local/share/bookokrat"
    ".local/state/bookokrat"
  ];

  hjem.users.${user}.xdg.data.files = {
    # 文件处理器：已有 mimeapps 默认项指向 bookokrat.desktop，保持这个名字，
    # 只带 FILE 参数（-d 与 FILE 在 bookokrat 里互斥）。
    "applications/bookokrat.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=bookokrat
      Comment=用 bookokrat 打开 EPUB/PDF/DJVU
      Exec=kitty --class bookokrat -e bookokrat %f
      Icon=x-office-document
      Terminal=false
      NoDisplay=true
      Categories=Office;Viewer;
      MimeType=application/epub+zip;application/pdf;image/vnd.djvu;
      StartupWMClass=bookokrat
    '';

    # 菜单入口：书库模式，固定书库为 ~/Documents。
    "applications/bookokrat-library.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=bookokrat
      GenericName=Terminal book reader
      Comment=在终端里阅读 EPUB/PDF/DJVU
      Exec=kitty --class bookokrat -e bookokrat -d ${home}/Documents
      Icon=x-office-document
      Terminal=false
      Categories=Office;Viewer;
      StartupWMClass=bookokrat
    '';
  };
}
