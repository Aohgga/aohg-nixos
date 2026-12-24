# flatpak 的声明式软件源和 override；实际执行由 framework 模块根据 init 后端生成。
{ ... }:
{
  imports = [ ../../../modules/services/flatpak.nix ];

  services.flatpak = {
    enable = true;
    remotes = [
      {
        name = "flathub";
        location = "https://dl.flathub.org/repo/flathub.flatpakrepo";
      }
      {
        name = "flatpark";
        location = "https://dl.flatpark.org/flatpark.flatpakrepo";
      }
    ];
    overrides.settings.global = {
      Context.filesystems = [
        "/nix/store:ro"
        "xdg-config/gtk-3.0:ro"
        "xdg-config/gtk-4.0:ro"
        "xdg-data/themes:ro"
        "xdg-data/fonts:ro"
        "/run/current-system/sw/share/themes:ro"
        "/run/current-system/sw/share/icons:ro"
      ];
      Environment.GTK_THEME = "adw-gtk3";
    };
    uninstallUnmanaged = false;
  };

  aohg.persistence.home.directories = [
    ".local/share/flatpak"
    ".var"
  ];
  aohg.persistence.system.directories = [ "/var/lib/flatpak" ];
}
