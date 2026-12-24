# 用户模块：XDG 用户目录映射。
{
  xdg.mime.enable = true;

  # Legion 的 Documents/Downloads/Games/Music/Pictures/Videos 指向 /data（见
  # hosts/Legion/config/system/xdg-dirs.nix），其余目录和 Mech 一样走持久化，
  # 两种情况下这份映射都成立。
  aohg.home.xdg.config.files."user-dirs.dirs".text = ''
    XDG_DESKTOP_DIR="$HOME/Desktop"
    XDG_DOCUMENTS_DIR="$HOME/Documents"
    XDG_DOWNLOAD_DIR="$HOME/Downloads"
    XDG_MUSIC_DIR="$HOME/Music"
    XDG_PICTURES_DIR="$HOME/Pictures"
    XDG_PROJECTS_DIR="$HOME/Projects"
    XDG_PUBLICSHARE_DIR="$HOME/Public"
    XDG_TEMPLATES_DIR="$HOME/Templates"
    XDG_VIDEOS_DIR="$HOME/Videos"
  '';
}
