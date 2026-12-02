{ config, lib, ... }:
let
  user = config.local.primaryUser.name;
  userAttrs = config.users.users.${user};

  # Mech 的 home 是 btrfs 子卷，单独持久化在 /persist-home；
  # Legion 的 /home 是 tmpfs，和系统共用 /persistent。
  mech = config.networking.hostName == "Mech";
  homeRoot = if mech then "/persist-home" else "/persistent";

  # 所有持久化路径集中在这里：应用模块只负责装东西和写配置，不再登记持久化。
  systemDirectories = [
    "/etc/NetworkManager/system-connections"
    "/etc/ssh"
    "/var/lib/AccountsService"
    "/var/lib/NetworkManager"
    "/var/lib/bluetooth"
    "/var/lib/colord"
    "/var/lib/nixos"
    "/var/lib/noctalia-greeter"
    "/var/lib/power-profiles-daemon"
    "/var/lib/private/mihomo"
    "/var/lib/systemd"
    "/var/lib/upower"
    "/var/log"
  ]
  ++ lib.optionals mech [
    "/etc/lact"
    "/var/lib/flatpak"
  ];

  homeDirectories = [
    ".android"
    ".cache/appimage-run"
    ".cache/fish"
    ".cache/fontconfig"
    ".cache/noctalia"
    ".config/qBittorrent"
    ".config/SPlayer-Next"
    ".config/aohg-nixos"
    ".config/appimage-manager"
    # bilibili-tui 的 config/credentials 和扫码 Cookie 都在这里
    ".config/bilibili-tui"
    ".config/bookokrat"
    ".config/btop"
    ".config/dconf"
    ".config/environment.d"
    ".config/fcitx5"
    ".config/fish"
    ".config/fontconfig"
    ".config/go-musicfox"
    ".config/gtk-3.0"
    ".config/gtk-4.0"
    ".config/luciole"
    ".config/mpv"
    ".config/mpv-handler"
    ".config/nvim"
    ".config/noctalia"
    ".config/umbriel"
    ".config/vm-curator"
    ".config/yazi"
    ".config/zed"
    ".dsh"
    ".local/bin"
    ".local/lib/ely-office"
    ".local/share/ElyOffice"
    ".local/share/PrismLauncher"
    ".local/share/app-manager"
    ".local/share/applications"
    ".local/share/bookokrat"
    ".local/share/color-schemes"
    ".local/share/fcitx5"
    ".local/share/fish"
    ".local/share/fonts"
    ".local/share/go-musicfox"
    ".local/share/icons"
    ".local/share/keyrings"
    ".local/share/nvim"
    ".local/share/org.localsend.localsend_app"
    ".local/share/qBittorrent"
    ".local/share/umu"
    ".local/share/zed"
    ".local/state/bookokrat"
    ".local/state/go-musicfox"
    ".local/state/luciole"
    ".local/state/mpv"
    ".local/state/nvim"
    ".local/state/noctalia"
    ".local/state/wireplumber"
    ".local/state/yazi"
    {
      directory = ".ssh";
      mode = "0700";
    }
    "Applications"
    "Desktop"
    "Projects"
    "Public"
    "Templates"
    "vm-space"
  ]
  ++ lib.optionals mech [
    ".cargo"
    ".config/VirtualBox"
    ".config/jellyfin-mpv-shim"
    ".config/lact"
    ".config/net.imput.helium"
    ".config/reims-ctl"
    ".local/share/backgrounds"
    ".local/share/flatpak"
    ".local/share/reims-ctl"
    ".rustup"
    ".var/app"
    "Archive"
    "Documents"
    "Downloads"
    "Games"
    "Music"
    "Pictures"
    "Videos"
    "VMs"
  ]
  # Glide 的包装用 MOZ_APP_DATA 把 profile 指到 .config/glide，程序自己默认用
  # .mozilla/glide，两处都要留着，否则 tmpfs 上会丢配置。
  ++ lib.optionals (!mech) [
    ".aspnet"
    ".config/glide"
    ".config/zen"
    ".mozilla/glide"
    ".local/share/Steam"
    ".steam"
  ];

  # 单文件必须用 symlink：bind mount 下 KConfig/QSaveFile 的 rename 会返回 EBUSY。
  homeFiles = [
    ".bash_history"
    ".config/mimeapps.list"
    ".gitconfig"
    ".local/share/recently-used.xbel"
  ];
in
{
  # Legion 的 homeRoot 就是 /persistent，两个定义要交给 mkMerge 合并，
  # 否则同一个 attrset 里会撞出重复的动态属性。
  environment.persistence = lib.mkMerge [
    {
      "/persistent" = {
        hideMounts = true;
        directories = systemDirectories;
      };
    }
    {
      "${homeRoot}" = {
        allowTrash = mech;
        hideMounts = true;
        users.${user} = {
          directories = homeDirectories;
          files = map (file: {
            inherit file;
            method = "symlink";
          }) homeFiles;
        };
      };
    }
  ];

  # 目标文件不存在时应用写入会静默丢失；开机先按清单补出空文件，
  # 新加的条目不用手动 touch。
  #
  # yazi 等不走 GIO 的应用会在文件所在挂载点顶层创建 .Trash-<uid>；
  # 持久化子卷根属于 nobody，需要预建并交给用户。
  systemd.tmpfiles.rules = [
    "d ${homeRoot}/.Trash-${toString userAttrs.uid} 0700 ${user} users -"
  ]
  ++ map (file: "f ${homeRoot}${userAttrs.home}/${file} 0600 ${user} users -") homeFiles;
}
