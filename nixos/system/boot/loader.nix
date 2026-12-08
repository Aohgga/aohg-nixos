# bootloader 参数（nrs 从 /etc/nrs/bootloader.conf 读取）。
{ ... }:
{
  boot.loader = {
    enable = true;
    # 原 nrs 的 NRS_KEEP；现在作为选项配置。
    maxGenerations = 5;
    # 生成 UKI（ukify）与 bootFiles，nrs 直接安装它。
    uki.enable = true;
    # systemd-boot 菜单停留秒数（loader.conf 的 timeout）；原配置是 0（直接启动）。
    timeout = 0;
    # systemd-boot 菜单分辨率；"max" = 固件支持的最高分辨率。
    consoleMode = "max";
    # 生成 UKI 与 bootFiles（与以往 nrs boot 的行为一致）。
  };
}
