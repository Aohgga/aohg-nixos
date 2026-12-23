# Mech：VirtualBox 宿主机（USB 直通需要 vboxusers 组）。
{
  config,
  pkgs,
  ...
}:
let
  vboxnet0UdevRules = pkgs.writeTextDir "etc/udev/rules.d/80-vboxnet0.rules" ''
    SUBSYSTEM=="net", ACTION=="add", ATTR{address}=="0a:00:27:00:00:00", NAME="vboxnet0"
  '';
in
{
  aohg.hardware.virtualbox.enable = true;
  aohg.hardware.virtualbox.dinit-health.enable = true;

  aohg.user.extraGroups = [ "vboxusers" ];
  aohg.persistence.home.directories = [ ".config/VirtualBox" ];

  # VBox 的 host-only 接口叫 vboxnet0（MAC 0a:00:27:00:00:00），但
  # systemd-udev 的 net naming 会按 MAC 把它重命名成 enx0a0027000000，
  # 于是 `vboxnet0` 服务看到的接口“不存在”。用 .link 文件钉住名字，
  # 再用一条 udev 规则兜底。
  environment.etc."systemd/network/10-vboxnet0.link".text = ''
    [Match]
    OriginalName=vboxnet0

    [Link]
    Name=vboxnet0
  '';
  services.udev.packages = [ vboxnet0UdevRules ];
}
