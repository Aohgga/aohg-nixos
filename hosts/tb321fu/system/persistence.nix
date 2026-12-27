{
  config,
  ...
}:
{
  aohg.persistence.system.directories = [ "/var/lib/tb321fu" ];

  aohg.persistence.btrfs.wipe = [
    {
      device = config.fileSystems."/".device;
      mountDir = "/btrfs_tmp";
      subvolume = "root";
      oldDir = "old_roots";
    }
    {
      device = config.fileSystems."/home".device;
      mountDir = "/home_btrfs_tmp";
      subvolume = "home-root";
      oldDir = "old_home_roots";
    }
  ];
}
