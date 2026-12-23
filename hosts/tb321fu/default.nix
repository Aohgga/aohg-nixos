# TB321FU 平板 host（dinit）。
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Qt6 的 xcb 光标实现只认 Xcursor.theme 资源；系统级 default 主题继承
  # Bibata。
  defaultCursor = pkgs.runCommand "default-cursor" { } ''
    mkdir -p $out/share/icons/default
    cat > $out/share/icons/default/index.theme <<'EOF'
    [Icon Theme]
    Inherits=Bibata-Modern-Ice
    EOF
    ln -s ${pkgs.bibata-cursors}/share/icons/Bibata-Modern-Ice \
      $out/share/icons/Bibata-Modern-Ice
  '';
in
{
  imports = [
    ../../modules/default.nix
    # 字体与光标尺寸沿用 Mech 的配置；不使用 Legion 的默认字体配置。
    ../../config/desktop/fonts.nix
    ../../modules/tb321fu/hardware/default.nix
    ../../modules/tb321fu/hardware/services.nix
    ../../modules/tb321fu/hardware/audio.nix
    ../../modules/tb321fu/hardware/reboot.nix
    ../../config/apps/System/flatpak.nix
    ../../config/apps/Development/zed-editor.nix
    ../../config/apps/Audio/musicfox.nix
    ../../config/apps/Audio/wiremix.nix
    ../../config/apps/Terminal/kitty.nix
    ../../config/apps/Terminal/elyterminal.nix
    ../../config/apps/Utility/fastfetch.nix
    ../../config/apps/Network/localsend.nix
    ../../config/apps/Network/helium.nix
    ../../config/apps/Development/editor.nix
    ../../config/apps/Development/git.nix
    ../../config/apps/Utility/search.nix
    ../../config/apps/Development/toolchain.nix
    ../../config/apps/Utility/wev.nix
    ../../config/apps/Graphics/swayimg.nix
    ../../config/apps/Video/mpv.nix
    ../../config/apps/Video/splayer-next.nix
    ../../config/apps/Network/curl.nix
    ../../config/apps/System/btop.nix
    ../../config/apps/Terminal/fish.nix
    ../../config/apps/System/gsettings-desktop-schemas.nix
    ../../config/apps/System/luciole.nix
    ../../config/apps/System/pciutils.nix
    ../../config/apps/System/usbutils.nix
    ../../config/apps/System/xdg-user-dirs.nix
    ../../config/apps/Terminal/yazi.nix
    ../../modules/tb321fu/desktop/tb321fu-mouselook.nix
    ../../modules/tb321fu/desktop/tb321fu-noctalia-keypad.nix
    ../../modules/tb321fu/desktop/tb321fu-umbriel.nix
    ./desktop/umbriel-current.nix
    ../../modules/tb321fu/apps/denial-apps.nix
    ../../modules/tb321fu/apps/denial.nix
    ../../modules/tb321fu/apps/droidloom.nix
    ../../modules/tb321fu/apps/tb321fu-steam.nix
    ../../modules/tb321fu/desktop/tb321fu-session.nix
    ./system/persistence.nix
  ];

  tb321fu.desktop.mouselook.enable = true;
  tb321fu.desktop.session.enable = true;
  tb321fu.desktop.umbriel.enable = true;
  programs.antimicrox.enable = true;
  tb321fu.apps.denialApps.enable = true;
  programs.denial.enable = true;
  programs.droidloom.enable = true;
  programs.droidloom.gapps = true;
  tb321fu.apps.steam.enable = true;

  # activation 前解密 agenix 的用户密码，与 Mech/Legion 使用同一份密文。
  dinit.stage2PreActivation = lib.optionalString
    (config.aohg.user.passwordFile == "/run/agenix/user-password")
    ''
      mkdir -p /run/agenix
      _password_fallback=/persistent/secrets/user-password
      if [ -r /persistent/etc/ssh/ssh_host_ed25519_key ]; then
        if ! ${pkgs.age}/bin/age -d -i /persistent/etc/ssh/ssh_host_ed25519_key \
          ${config.aohg.secretsPath}/user-password.age > /run/agenix/user-password 2>/run/agenix/user-password.err; then
          cp "$_password_fallback" /run/agenix/user-password 2>/dev/null
        fi
      else
        cp "$_password_fallback" /run/agenix/user-password 2>/dev/null
      fi
      if [ -s /run/agenix/user-password ]; then
        chmod 0400 /run/agenix/user-password
      fi
    '';

  dinit.enable = true;
  dinit.initrd.enable = true;
  dinit.turnstile.enable = true;
  services.dinit-health.enable = true;
  aohg.services.hwclock.enable = true;
  programs.plymouth.enable = true;
  programs.umbriel.dinit-health.enable = true;
  programs.noctalia.dinit-health.enable = true;
  programs.umbriel.package = pkgs.tb321fu-umbriel;
  aohg.greeter.package = pkgs.tb321fu-noctalia-greeter;
  programs.ydotool.enable = true;
  programs.ydotool.dinit-health.enable = true;
  hardware.uinput.enable = true;
  aohg.user.extraGroups = [
    config.programs.ydotool.group
    "dialout"
  ];
  aohg.pam.environment.DENIAL_NO_HARDWARE_CURSOR.default = "1";
  # 由 Nix home 接管；.local 保留为运行时数据，不做覆盖。
  aohg.home.excludePaths = [ ".local" ];
  programs.dconf.profiles.user.databases = [
    {
      settings = {
        "org/gnome/desktop/interface" = {
          gtk-theme = "adw-gtk3";
          icon-theme = "Papirus";
          cursor-theme = "Bibata-Modern-Ice";
          cursor-size = lib.gvariant.mkInt32 20;
          font-name = "苹方-简 10";
          color-scheme = "prefer-dark";
        };
      };
    }
  ];
  # NetworkManager 的 hotspot 模式需要 dnsmasq 在服务 PATH 中。
  environment.systemPackages = [
    defaultCursor
    pkgs.agenix
    pkgs.dnsmasq
  ];
  # 平板的 systemd 配置同样关闭 ppd，只由 tuned-ppd 提供性能档位。
  services.power-profiles-daemon.enable = lib.mkForce false;
  services.elogind.settings.Login.HandlePowerKey = "ignore";
  services.zram-swap.enable = true;
  services.zram-swap.memoryPercent = 100;
  services.udev.packages = [
    (pkgs.writeTextDir "lib/udev/rules.d/80-tb321fu-hide-vendor-partitions.rules" ''
      KERNEL=="sda[0-9]*", SUBSYSTEM=="block", ENV{ID_PART_ENTRY_NAME}!="userdata", ENV{UDISKS_IGNORE}="1"
    '')
  ];
  services.scx-loader.enable = true;
  services.scx-loader.defaultSched = "scx_lavd";
  services.tuned.enable = true;
  services.tuned.ppdSupport = true;
  services.tuned.ppdSettings.main.default = "performance";

  networking.hostName = "tb321fu";
  services.openssh.settings.PasswordAuthentication = lib.mkForce true;
  boot.loader.enable = true;
  boot.loader.uki.enable = lib.mkForce false;
  boot.loader.timeout = lib.mkForce 5;

}
