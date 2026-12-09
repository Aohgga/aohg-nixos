# 本仓库自写：btrfs 子卷 wipe。host 用 aohg.persistence.btrfs.wipe 声明要重置的子卷。
{ config, lib, utils, ... }:
let
  cfg = config.aohg.persistence.btrfs;

  wipeSubvolume =
    {
      device,
      mountDir,
      subvolume,
      oldDir,
    }:
    {
      unitConfig.DefaultDependencies = false;
      serviceConfig.Type = "oneshot";
      wantedBy = [ "initrd.target" ];
      before = [ "sysroot.mount" ];
      requires = [ "${utils.escapeSystemdPath device}.device" ];
      after = [
        "${utils.escapeSystemdPath device}.device"
        "local-fs-pre.target"
      ];
      script = ''
        mkdir -p ${mountDir}
        mount ${device} ${mountDir}
        trap 'umount ${mountDir}' EXIT

        if [[ -e ${mountDir}/${subvolume} ]]; then
          mkdir -p ${mountDir}/${oldDir}
          timestamp=$(date --date="@$(stat -c %Y ${mountDir}/${subvolume})" "+%Y-%m-%d_%H:%M:%S")
          mv ${mountDir}/${subvolume} "${mountDir}/${oldDir}/$timestamp"
        fi

        for i in $(find ${mountDir}/${oldDir}/ -mindepth 1 -maxdepth 1 -mtime +14); do
          btrfs subvolume delete --recursive "$i"
        done

        btrfs subvolume create ${mountDir}/${subvolume}
      '';
    };
in
{
  options.aohg.persistence.btrfs.wipe = lib.mkOption {
    type = lib.types.listOf (lib.types.submodule {
      options = {
        device = lib.mkOption { type = lib.types.str; };
        mountDir = lib.mkOption { type = lib.types.str; };
        subvolume = lib.mkOption { type = lib.types.str; };
        oldDir = lib.mkOption { type = lib.types.str; };
      };
    });
    default = [ ];
    description = "开机前要重置的 btrfs 子卷；由 host 声明。";
  };

  config.boot.initrd.systemd.services = lib.listToAttrs (
    map (w: {
      name = "wipe-${w.subvolume}";
      value = wipeSubvolume w;
    }) cfg.wipe
  );
}
