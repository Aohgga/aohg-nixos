# Legion 主机：services/audio.nix
{
  pkgs,
  luciolePkg,
  ...
}:
{
  programs.pipewire = {
    enable = true;
    alsa.enable = true;
  };

  services.rtkit.enable = true;

  xdg.sounds.enable = true;

  xdg.portal = {
    enable = true;
    portals = [
      pkgs.xdg-desktop-portal-gtk
      luciolePkg
    ];
  };

  environment.etc."xdg/xdg-desktop-portal/portals.conf".text = ''
    [preferred]
    default=gtk
    org.freedesktop.impl.portal.FileChooser=luciole
  '';

  environment.etc."xdg/xdg-desktop-portal/umbriel-portals.conf".text = ''
    [preferred]
    default=gtk
    org.freedesktop.impl.portal.FileChooser=luciole
  '';

  # 启动画面：plymouthd 在脚本化 initrd 中启动
  #（dinit.initrd.plymouth），在 switch_root 之后继续存在，并在整个
  # 启动过程中播放动画。`plymouth-quit` 等待 greetd 的前置条件就绪，然后
  # 以 --retain-splash 退出，因此 greetd 的合成器会绘制在最后一帧
  # 启动画面上，而不是绘制在控制台文字上。

  environment.systemPackages = [ pkgs.wireplumber ];
}
