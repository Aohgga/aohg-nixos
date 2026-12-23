{ writeTextDir }:
writeTextDir "lib/udev/rules.d/80-tb321fu-hide-vendor-partitions.rules" ''
  KERNEL=="sda[0-9]*", SUBSYSTEM=="block", ENV{ID_PART_ENTRY_NAME}!="userdata", ENV{UDISKS_IGNORE}="1"
''
